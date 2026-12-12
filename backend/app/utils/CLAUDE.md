# `backend/app/utils/`

Shared helpers every feature may use. The rules that matter:

- **`breached.py`** sends Pwned Passwords only the first 5 hex characters of the password's SHA-1, with a 2s deadline on the whole call on a small thread pool, so a slow answer holds no request thread (sign-up ends its database transaction first). It fails open, logging `breach_check_failed`, so an outage never stops sign-up.
- **`links.py`**: emailed links are signed with `SECRET_KEY`, with one salt per purpose, so a token minted for one purpose is refused by every other. A token's payload is `[email, state]`, the state being what must stay true for the link to work, which the caller compares. `app_link` builds a link from `APP_URL`, never the request's Host, with its params in the fragment, which no server log sees.
- **`keys.py`**: every HMAC of `SECRET_KEY` the app makes goes through `keyed`, under a key derived for its purpose (`job`, `link-state`, `account`), so a value one purpose shows is never valid for another. ruff bans `hmac.new` everywhere else.
- **`ids.py`**: `ID_MAX`, the largest id a URL or cursor may hold. **`passwords.py`** hashes at most `PASSWORD_HASH_CONCURRENCY` passwords at once, so a login burst can't take every thread.
- **`errors.py`**: `error_response` builds the one error body every route and handler returns; `quota_exceeded` is the 409 a feature answers at its cap, `service_unavailable` the 503 of an outage.
- **User text is stored verbatim**, markup included; output safety is the render layer's job (React escapes text by default). Never render user text with `dangerouslySetInnerHTML` without sanitizing it there.

## The log (`log.py`)

- Every line the backend image writes is one JSON object (`JsonFormatter`, used by gunicorn, `wait_for_services.py`, the worker and the migrations too); CI's E2E job fails on a line that isn't. The one exception: when a worker fails to boot, gunicorn prints the exception a second time as plain text. A line logged during a request carries nginx's `request_id`. Requests are logged once, by nginx.
- `security_event(event, **fields)` logs on `app.security` with the client's address. The events: `login_succeeded`, `login_failed`, `registration_requested`, `password_reset_requested`, `registered`, `password_reset`, `password_changed`, `session_revoked`, `email_change_requested`, `email_changed`, `email_change_undone`, `refresh_refused`, `token_invalid`, `link_refused`, `logout`, `logout_all`, `wrong_password`, `account_deleted`, `data_exported`, `rate_limited`, and from the worker `job_refused`. `tests/unit/utils/test_log.py` fails when an event the code logs is named neither in this file nor in `docs/deployment.md`: name a new one in both.
- Log ids, never a password, token, CSRF value or email; each event's test checks that none appears. An account is logged as `account`, a keyed hash of its email.

## The Redis service (`redis_service.py`)

- The refresh-token allowlist, by session: each sign-in starts a session (`sid`, a claim of both tokens, kept through every rotation), at most `MAX_SESSIONS_PER_USER` per user with the oldest evicted. A session keeps its device name, never the raw User-Agent. Keys sit under the app's ACL prefix, and braces keep a user's keys on one node of a clustered Redis.
- A refresh token is valid only while it is its session's current one, and refresh swaps old for new in one Lua script, so a token rotates exactly once: of two requests racing with the same token, the second gets 401, never a second session.
- Read the instance with `get_redis_service()`, never import it.
- **Outages fail fast:** short client timeouts, and once a call proves Redis unreachable, the token store and the job queue stop calling it for `RECONNECT_INTERVAL_SECONDS`, so requests don't hang (looking up a stopped container's name alone can take seconds). Login and refresh answer 503 when the new refresh token cannot be recorded.

## Jobs (`jobs.py`)

- A feature declares a job from its blueprint (`@job(<blueprint>)`, named `<blueprint>.<function>`) and queues it with `.send(...)`, JSON arguments only (ids and addresses, never objects).
- **Before or after the commit:** queue before committing when the job is the request's point, and then the job must not read a row the request writes, which the worker cannot see until the commit (pass it the values). When the write must stand on its own, queue after committing and catch and log `JobQueueUnavailable`, as the password reset does, or a Redis outage answers 503 with the row already saved and the retry saves it again.
- A message can only name a declared job, so a write to Redis cannot run arbitrary code (why not RQ: docs/decisions/deploy-and-infrastructure.md), and every message is signed under the `job` key; the worker drops one with no or a wrong signature, logged as `job_refused`, so a Redis password alone cannot choose a job's arguments.
- Each app gets its own broker (`init_jobs`, never Dramatiq's global one); `UnitTestConfig` queues on the in-memory `StubBroker`.
- A failed job is retried ten times, backing off from 15s to an hour (about three hours); `PermanentJobFailure` is not retried; one out of retries stays in Redis a day, since its arguments may hold an address; a job runs a minute at most (`test_jobs.py` pins these).
- Only the worker runs the queue's upkeep, which calls `KEYS`; the app's broker never does, since its Redis user may not.
- `backend/worker.py` runs the worker (`python worker.py`, not Dramatiq's own command, which would log each job's arguments as plain text) and refuses to start without `EMAIL_URL`, `EMAIL_FROM` and `APP_URL`.
- Dramatiq's `RedisBroker.close` closes nothing, so `close_jobs` closes the client; a test that builds its own app closes it with `close_app`, or the open socket fails pytest whenever the garbage collector finds it.

## Mail (`mail.py`)

`send_email`, from a job only: SMTP with the certificate and host name checked, STARTTLS never optional. A 5xx refusing the recipient or the message is a `PermanentJobFailure`; any other failure is retried. Neither error carries the server's words, which often quote the address. It logs `email_sent` with the Message-ID, never the address.
