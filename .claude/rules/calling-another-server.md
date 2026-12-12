---
paths:
  - "backend/app/utils/**"
  - "backend/ruff.toml"
  - "backend/app/config.py"
---

## Calling Another Server

What a call to another service needs, whichever feature or job makes it. Pwned Passwords (`utils/breached.py`) is the worked example (in parentheses); the mail server (`utils/mail.py`) follows the same rules.
- **One file per service.** A client more than one feature uses goes in `utils/`, the shared core, so the import rules need no change; one feature's own stays in its package. List the file in `ruff.toml`'s per-file-ignores, naming the service: `TID251` refuses every way to reach another server (`urllib.request`, `http.client`, `socket`, `smtplib`, `requests`, `httpx`) anywhere else, so that list is the one record of the third parties the backend talks to. A service's own SDK goes in `requirements.in`, and its module joins the banned list beside them.
- **Its URL is a setting** in `config.py` (`<SERVICE>_URL`): unset in the unit and integration configs, so no test or CI run reaches it, and in production the real API by default, anything but `https://` refused. (`PWNED_PASSWORDS_URL`.) An API key is an environment variable too: add it to the `environment:` list of the container that calls the service in `docker-compose.yml` (the worker's, when a job makes the call; the backend and the worker both reach the internet through `edge`) and to `.env.prod.example`, to `check_compose.py`'s `REQUIRED_SECRETS` if the app cannot run without it, and on a platform inject it from the secret store (`docs/deployment.md`, "Deploying to a Platform").
- **The call** has a deadline on the whole of it, not only a socket timeout, which bounds each read but not the name lookup (`breached.py`'s thread pool, so a slow answer holds no request thread); introduces itself by `APP_NAME`; sends the least user data the service needs (5 characters of a hash); and fails on purpose: open, logged, letting the request through (the breach check), or closed, answering 503 through `service_unavailable`. Its log line names the failure's kind alone, never the user's data or the service's answer.
- **A cache** in Redis gets a key prefix of its own, added to the app user's ACL in all three compose files (`check_compose.py` fails while they differ) and to `tests/integration/test_redis_acl.py`'s keys the app user may touch and the worker may not; it is read and written through a `RedisService` method (`utils/redis_service.py`), with its stand-in on `FakeRedisService` (`tests/conftest.py`). Every key gets a TTL, since Redis runs `noeviction`, and a failed read or write costs a fresh fetch, not a 503.
- **Tests never reach the service.** Unit tests replace the call, or run a real local server to cover a slow or garbled answer (`test_breached.py`'s `local_api`), marking such an import `# noqa: TID251`. E2E either points the URL at a stand-in container in `docker-compose.test.yml`'s `e2e` profile, as Mailpit stands in for the mail server, or leaves it unset and checks the page without it.
- **Privacy:** a row in `docs/personal-data.md`'s table saying what is sent and what is kept, and the provider named in the privacy notice (that file's "Before launch").
