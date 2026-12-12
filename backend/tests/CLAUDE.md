# Backend tests

The rules every test follows are in `.claude/rules/tests.md`. Tests mirror the app: a folder per feature and `utils/`, with tests of the whole app at the top. Shared fixtures are in `tests/conftest.py`; a feature keeps its own in its folder's `conftest.py`.

## Unit (`tests/unit/`)

- `UnitTestConfig`: SQLite in-memory, no Redis, no rate limiting. Route tests live here too.
- The app treats a missing token store as an outage, so every unit test gets the in-memory `fake_redis` automatically; request `no_redis` to test the outage.
- Fixtures worth knowing (`tests/unit/conftest.py`, `tests/conftest.py`): `logged` and `security_events` read the log as production writes it; `outbox` stands in for the mail server (`fail_with` for an SMTP failure); `jobs` lists what a request queued, `run_jobs` runs it with a real worker, `queue_down` makes queueing fail; `register` signs up as the link's page does, with `link_token` minting the emailed token.
- Passwords hash at a tiny scrypt cost (`cheap_password_hashing`, autouse); `test_passwords.py` pins production's.
- `pytest.ini` turns on strict mode and fails on any warning. Coverage is branch coverage at 95%, and `run_tests.sh unit` also fails any one package of `app/`, or the core files, below 95%, so a feature cannot hide its gaps in the total.
- `pytest-randomly` shuffles the order each run: replay one with `pytest --randomly-seed=<seed>` from the header. Any fixture whose code uses `current_app` must request `app`, not rely on another test having created it.

## Integration (`tests/integration/`)

Real MySQL (port 3307) and Redis (port 6380) from `docker-compose.test.yml`. Reserve these for what SQLite cannot show: column sizes, case-insensitive email matching, `ON DELETE CASCADE`, the UTC session time zone, dropped pooled connections, the Redis token store and rate-limit counters under the app's ACL user, the job queue under both Redis users, sign-up, a password reset and an email change end to end through the worker and Mailpit (the `worker` fixture, `mailpit.py`), email through Mailpit, and the migrations themselves (`test_migrations.py` fails if the models have drifted from them).
