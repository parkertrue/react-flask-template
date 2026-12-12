# `backend/app/auth/`

The `User` model (auth logic lives on it), the auth schemas, the emails it sends (`emails.py`) and the `auth` blueprint: sign-up and password reset (two steps each), login, logout, logout-all, refresh, and clear-cookies for when logout itself fails. `errors.py` holds the answers more than one module gives (the token refusals the JWT loaders share, and those the auth and account routes share). Every app keeps this package.

## Sessions

- A session ends after 7 days without a refresh (`SESSION_IDLE_TIMEOUT`) and 30 days after login however often it refreshes: the `auth_time` claim is carried through every rotation.
- Logout is best effort; logout-all answers 503 if Redis could not revoke the sessions, since that is its whole effect.
- The refresh cookie is `__Secure-refresh_token`, so it is `Secure` in every environment; browsers accept that on `http://localhost`.

## Emailed links (sign-up, password reset)

- **Sign-up makes no account until the address is proven** (docs/decisions/auth-and-accounts.md). The first step answers 202 whatever the address and only queues a job: a new address gets a link to finish signing up, a registered one a note that it already has an account, so the form never tells a stranger which addresses have accounts. The job sends nothing to an address the form would refuse.
- **The completion makes the account from the token's address**, never one the client sends; it clears any sessions Redis still holds under the new id (a restored backup hands ids out again) and claims the link in Redis, so each link works once (503 while Redis is down, nothing made).
- **A password reset** answers 202 whatever the address and emails only an address that has an account. Its token carries the account's `password_state` (an HMAC of the password hash), so the link works only until the password changes, with no Redis claim; the new hash is written only while the old one is still there (a conditional `UPDATE`), so of two requests racing with one link the second is refused. It ends every session and signs in nowhere, so a link alone never opens a session. The "password changed" email (ASVS 6.3.7) is queued after the commit, and a queue failure there is logged, not a 503, since the password has changed.
- Link lifetimes are constants (`REGISTRATION_LINK_HOURS`, `PASSWORD_RESET_LINK_HOURS`) that the frontend's `authService.ts` mirrors.
- `models.py`'s `keyed_hash` is the one HMAC the link states use (`User.password_state`, the email change's `change_state`), under `utils/keys.py`'s `link-state` key.
- Emails name the app (`APP_NAME`), keep each paragraph on one line for the reader's mail app to wrap, and end with a link to the privacy notice.
- **Words:** what users see says "Sign up" (labels, `/signup`, `/signup/complete`); the code, the API's routes, the job, the link's purpose, the log events and the error codes say "register".
- Sign-up's second step must send `terms_version` equal to `TERMS_VERSION` (raised by one when the terms change), or it answers 409 `TERMS_OUTDATED`.

## Rate limits

- Only the auth routes and the account routes that take a password, send an email or read everything declare a rate limit: a per-IP quota on the whole API would lock out users sharing an address (docs/decisions/rate-limits.md).
- Login is limited loosely per IP, tightly per account and IP (so a stranger's wrong guesses lock out only the stranger's address) and loosely per account alone, a budget account deletion's and the account routes' wrong passwords share (`account_password_limit`); only failed logins count toward the account limits.
- Sign-up and an email change's new address share one per-address email budget (`emails_to_address_limit`), so no one can use the app to flood an inbox; the password reset has a budget of its own (`password_reset_emails_limit`), so a stranger's sign-up requests cannot use up the owner's way back in (a stranger's resets still can, docs/decisions/auth-and-accounts.md).
- A rate-limit key reads the request, the token or `current_user`, never the database: Flask-Limiter takes any error in a key for a Redis outage and keeps retrying while MySQL is down (`tests/unit/test_rate_limit_keys.py`).
- Read each route's budgets from its decorators.

## Emails and passwords

- `schemas.py` accepts only a plain `local@domain` email whose local part is ASCII (deliverable without SMTPUTF8) and stores it in ASCII form (`bücher.de` → `xn--bcher-kva.de`). `normalize_email` is the one canonical form, which the login rate limit keys on too; a body without a valid address gets the fixed key `email:invalid`, so no key is made from what a client sent.
- **Every password the app accepts is one `Password` type** with NIST SP 800-63B's rules: NFKC-normalized before the length checks and hashing, 15-128 characters counted in code points, no composition rules, every script and emoji accepted, control characters refused. A rule loosened for one is loosened for all.
- Setting a password (sign-up, a reset, a change) also refuses, before a link is spent, one holding the account's address, its local part or `APP_NAME` (`is_guessable`, ASVS 6.2.11; login never checks it), then one found in Pwned Passwords (`utils/breached.py`).
- `frontend/src/utils/validation.ts` mirrors these rules, counting with `Array.from(...).length`.

## Pitfalls

- **Flask-Limiter scopes:** a `@limiter.limit` counter is scoped to its endpoint, so the same key on two routes still counts twice. Share one counter with `limiter.shared_limit(..., scope=...)`, as `account_password_limit` (`auth/routes.py`) does for login and account deletion.
