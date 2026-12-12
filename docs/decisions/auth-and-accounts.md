# Auth and accounts

Accepted trade-offs: what goes here, the entry format and how audits use it are in [README.md](README.md).

**Access token in localStorage.** The 15-minute access token is readable by
any XSS; the refresh token stays in an HttpOnly cookie. Mitigated by the short
expiry, the CSP, and React's escaping. Keeps the client simple: no cookie for
API calls, so no CSRF on them. See the comment in `frontend/src/auth/storage.ts`.
*Revisit when:* the app renders third-party or user-supplied HTML.

**One set of password rules, at login too** (user, 2026-11-09). Every
password the app accepts (sign-up, login, a reset, account deletion, an
email change, a password change) is one `Password` type: 15 to 128
characters, NIST's minimum for a password that is the only factor, with no
composition rules. Login applies the length too. *Revisit when:* the rules
tighten on a deployment with real users, which then needs login to accept
the old ones while a password change replaces them.

**scrypt at Werkzeug's default cost.** Password hashes use `scrypt:32768:8:1`
(N=2^15), below OWASP's N=2^17. Raising it costs about 4× the CPU and memory
per hash (~128 MB), which has to be sized against the real server's CPU,
memory limit and `PASSWORD_HASH_CONCURRENCY` (`docs/deployment.md`,
"Before Going Live"). *Revisit when:* the app runs on its production hardware.

**A breached-password check that fails open** (user, 2026-11-09). Sign-up, a
password reset and a password change check a new password against Pwned
Passwords' range API (`backend/app/utils/breached.py`), as NIST SP 800-63B
requires: 5 characters of its SHA-1 leave the server, padded. If the service
is down or slow (2 s for the whole call, on a pool of 4 threads, so it holds
no request thread or database connection), the password is accepted and
`breach_check_failed` logged, since a third party's outage must not stop
sign-up. Login, account deletion and an email change only compare, so never
check. CodeQL's `py/weak-sensitive-data-hashing` alerts on that SHA-1 (in
`breached.py` and its test) were dismissed as false positives: SHA-1 is how
the API names a password, the full hash never leaves memory, and stored
passwords stay scrypt. *Revisit when:* the service's outages show up often in
the log, or the app holds data that justifies refusing sign-up while it is down.

**No refresh-token reuse detection.** A replayed, already rotated refresh token
gets 401 `AUTH_TOKEN_REVOKED`, but does not revoke the rest of that user's
sessions. Revoking on reuse would also log out a second tab that lost the
rotation race. *Revisit when:* the app holds data that justifies logging users
out on a false positive.

**Sign-up proves the address first, and answers every address alike**
(user, 2026-11-09). `POST /api/auth/register` takes an email alone, answers
202 whatever the address, and queues either a link to finish (24 hours) or,
for a registered address, a note saying so. No row exists until the link is
used, so the form never tells a stranger which addresses have accounts, and a
mistyped address leaves nothing behind. Each link works once, even after the
account it made is deleted (its hash is kept in Redis for its lifetime). The
costs: two steps, and nobody can sign up while email or Redis is down or
email is unconfigured (a local production run included). *Revisit when:* an
app needs accounts without a verified email (an invitation flow, SSO), or the
24-hour window proves too short or too long.

**A logout ends access at the device's next request, except while Redis is
down** (user, 2026-11-19). Every access token names its session (`sid`), and
the user loader checks in Redis (one ZSCORE per signed-in request) that it is
still live, so logging out, ending a device from the account page, and "Log
out all devices" all take effect at that device's next request (ASVS 5.0
chapter 7). A password change or reset refuses older tokens through
`password_state`, with no Redis at all. While Redis is unreachable the
session check is skipped (fail open), so signed-in pages keep working;
refresh and login still fail closed, so a session ended during an outage
lasts at most its 15-minute access token. Refusing every signed-in request
while Redis is down was weighed and dropped: it turns a Redis outage into an
outage of the whole signed-in app. *Revisit when:* a session ended during a
Redis outage must stop at once, or the per-request lookup shows in
`upstream_response_time`.

**A distributed lockout is still possible, for an hour at a time.** Login is
limited per account and IP (5 failures a minute), so one attacker locks out
only their own address, but the per-account cap (100 failures an hour, from
any address) can still be filled by a botnet, keeping the owner out until
the hour passes. The cap is what bounds distributed password guessing, so it
stays. Recovery has the same weakness, for a day: a password reset's own
per-address budget (3 an hour, 6 a day, from any address) bounds the mail one
inbox can be sent, so a stranger who spends it leaves the owner's reset at
429 until the day's window ends (sign-up and email changes have a budget
of their own). *Revisit when:* users report lockouts, or the app holds accounts
worth targeting (then a CAPTCHA or an emailed unlock link instead of the hard
cap, and a CAPTCHA once an address's reset budget runs low).

**An undo link works for 7 days, whatever changed since** (user,
2026-11-20). After an email change, the old address gets a link that moves
the account back and ends every session. Its state names only the account
(id and creation time), so an intruder who changed both the address and the
password cannot outrun it. The cost: for those 7 days, whoever reads the old
inbox can take the account back, including a mailbox the owner left because
it was compromised, reclaimed by an employer or lost with a lapsed domain.
*Revisit when:* users report accounts taken back from an old address, or the
app holds data that justifies support-assisted recovery instead.

**A token in a link travels in the URL fragment, and the page posts it
after a click** (user, 2026-11-08). Every emailed link that carries a secret
is `https://<host>/<page>#token=...` (`app_link`, `backend/app/utils/links.py`).
Browsers send a fragment to no server and in no Referer. nginx's error log
writes the whole request line for a 413, 502 or 504, so a token in a query
string would land there whenever the backend restarts; lowering `error_log`
to `crit` was dropped, since it loses the upstream errors an outage is
diagnosed from. The page asks for one click before posting, since mail
scanners open links and some run their scripts; sign-up's page asks for the
password, which is that click. *Revisit when:* never for secrets; a link
that carries no secret may use a query string.

**The data export is one synchronous JSON response, with no password asked
for** (user, 2026-11-08). `GET /api/account/export` reads every registered
feature's rows in one request. Every feature caps a user's rows (the notes example: about
300 KB at most), which bounds the response; a background export would add
file storage, its cleanup and an emailed download link for no gain. A stolen
session can already read every row through the other routes, so a password
adds nothing. The logs are not in it: the privacy notice takes requests for
them by email. *Revisit when:* a feature's per-user data can outgrow one
response (file uploads, a long history), or the export holds anything the
other routes never show (then ask for the password).

**`email-validator` is called directly, not through Pydantic's
`EmailStr`.** `EmailStr` accepts a display name (`Name <a@b.c>`), allows
SMTPUTF8 local parts, and returns the Unicode form. `normalize_email` needs
`allow_smtputf8=False` and the `ascii_email` form, which keeps one mailbox
per account and is the login limit's key. *Revisit when:* Pydantic's email
type gains those options.
