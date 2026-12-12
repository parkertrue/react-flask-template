# Backend (`backend/app/`)

Each feature package has its own `CLAUDE.md` (`app/auth/`, `app/account/`, `app/notes/`), as do `app/utils/` and `tests/`. Schemas and the frontend's generated types: `.claude/rules/schemas-and-types.md`; a new feature: `.claude/rules/feature-backend.md`.

## Dependencies

Python dependencies: edit `requirements.in` (runtime) or `requirements-dev.in` (tools), then run `lock_deps.sh` (Docker) to regenerate the pinned `.txt` locks. Never edit the `.txt` files by hand. `requirements.in` lists every package the backend's code imports, even one another package brings along (`tests/unit/test_requirements.py`).

## Layout and imports

One package per feature (`account/`, `auth/`, `health/`, `notes/`), each with modules named by role (`models.py`, `schemas.py`, `routes.py`), around a shared core (`__init__.py`, `config.py`, `utils/`). Imports point one way: the core imports no feature; a feature uses the core and `auth/` (every app keeps it), never another feature; and only the factory imports `features.py`, the one list that wires features in. `tests/unit/test_import_rules.py` enforces this, and ruff bans relative imports (`TID252`), which it could not see. `features.py` is the one place a feature plugs in; importing a feature's routes imports its models, which is how Flask-Migrate sees every table.

## The factory (`__init__.py`)

- **No CORS:** the browser only ever calls a relative `/api`, same-origin in every environment (Vite's proxy in dev, nginx elsewhere).
- **The JWT blocklist fails closed:** if Redis is unavailable, every refresh token is refused with a 503 `SERVICE_UNAVAILABLE`, not a revocation, so clients keep their session and retry instead of signing the user out.
- **The JWT user loader** looks up the token's user on every `@jwt_required` request. A token carries its account's `created_at`, so after a restored backup hands an id out again an old token never works as the new account, and its `password_state`, so a password change refuses every earlier token on every device; an access token whose session (`sid`) has ended is refused too (skipped while Redis is unreachable, docs/decisions/auth-and-accounts.md). Routes read the user as `flask_jwt_extended.current_user`, never from `get_jwt_identity()` (ruff bans it).
- **`Cache-Control: no-store`** on every response unless the route sets its own, since API bodies carry tokens and private data.
- **Outages answer 503 `SERVICE_UNAVAILABLE`:** a MySQL outage (SQLAlchemy's `OperationalError`/`InterfaceError`) and a job that cannot be queued (`JobQueueUnavailable`). Other database errors stay 500s, since they are bugs.
- **One error shape** for every HTTP error, through one `HTTPException` handler. Add a status to `HTTP_ERRORS`, and its code to the frontend's `ERROR_CODES` (`src/api/errors.ts`), when the frontend needs to tell it apart.

## Configuration (`config.py`)

- `APP_ENV` is the only switch that selects a config class: no other env var may promote or demote one.
- `TRUSTED_PROXY_COUNT`: production trusts one proxy, nginx, so rate limits key on the real client IP; a deployment without nginx sets its own count.
- The database URL stays a SQLAlchemy `URL`, which prints its password as `***`; the Redis URL is a string, since Flask-Limiter takes nothing else.
- `ProductionConfig` refuses to start on a weak or placeholder `SECRET_KEY`, the example file's placeholder passwords, an external database without `ssl_ca` or Redis without `rediss://`, any URL option that switches off certificate checks, plain `smtp://`, and an `http://` `APP_URL`. `wait_for_services.py` builds the config before it waits, so such an error fails at once.
- In production, `wait_for_services.py` also reads `SHOW GRANTS` for `DATABASE_URL`'s user and refuses to start unless it holds only `SELECT, INSERT, UPDATE, DELETE` on its own database (`tests/integration/test_db_users.py`); there is no opt-out.
- Settings for other servers (`PWNED_PASSWORDS_URL`, `EMAIL_URL`, `APP_URL`) are unset in tests and dev, so no test calls a third party; the email settings and `APP_URL` exist only in the worker.
- `APP_NAME` equals the frontend's (`appInfo.ts`); `MAX_CONTENT_LENGTH` (16 KB) equals nginx's cap.
- Rate-limit counters fall back to per-worker memory while Redis is down, and a failed login a full Redis refuses to count is logged, not a 500 (`RATELIMIT_SWALLOW_ERRORS`).
- MySQL calls time out (connect 5s, each query 15s, `DB_QUERY_TIMEOUT`), so a hung database frees request threads well before nginx's 60s; `migrate` sets 0, since a migration may run longer.

## Models

- A model subclasses `Model` from `app`: `db.Model` at runtime, the typed `Base` to mypy, which cannot see what Flask-SQLAlchemy builds.
- A column's size is a named constant beside it (`EMAIL_MAX_LENGTH`) that the schemas import; migrations keep literal sizes, since each is a snapshot.
- A list that grows needs an index on its owner and id (`.claude/rules/feature-backend.md`); in its generated migration keep only `drop_table` in `downgrade()`, since MySQL will not drop an index a foreign key uses and dropping the table drops its indexes anyway.
- A table that holds a user's rows references `users.id` with `ondelete='CASCADE'`, so deleting the `users` row deletes the rest (`tests/unit/test_foreign_keys.py`), and is registered for the data export with `register_export` (`utils/exports.py`; `tests/unit/test_exports.py`).

## Migrations

Revision ids are `NNNN_<name>`, given with `--rev-id`, and each file is named after its id alone. `0001_users` is the auth table every app keeps; `0002_notes` belongs to the example feature and is deleted with it, so a new app's migrations chain straight onto `0001_users`.

`health/` (`GET /api/health`) has no rate limit; the Docker healthchecks and Playwright wait on it.
