# Core: setup, commands, naming

## Environment Setup

`.env.dev` and `.env.test` are committed with throwaway values (dev services bind to 127.0.0.1 only), so dev and test run as cloned. Only `.env.prod` is gitignored (with `.env.deploy`, which `deploy.sh` writes): copy it from `.env.prod.example`, which lists just the twelve per-deployment values (database name, the app's and the migration user's names and passwords, the root password, the app's and the worker's Redis passwords, `SECRET_KEY`, `SERVER_NAME`, the domain nginx serves, and `EMAIL_URL` and `EMAIL_FROM`, the mail server and the sender), plus `COMPOSE_PROFILES=bundled-db,bundled-redis`, which runs the bundled `db` and `redis` (`docs/deployment.md`, "External Database or Redis": drop a profile and set that service's URLs to use an external one); hosts, ports and `APP_ENV` are fixed in the compose files. The app reads one URL per service, `DATABASE_URL` and `REDIS_URL` (`config.py`'s `database_url` and `redis_url`), which `docker-compose.yml` builds from those parts unless `.env.prod` sets the URL itself; `.env.dev` and `.env.test` spell them out. `FLASK_DEBUG=0 ./run_dev.sh` overrides the dev file's debug setting for one run. Unit tests need no env file (`UnitTestConfig` requires no MySQL/Redis settings, and `tests/conftest.py` supplies `SECRET_KEY`).

`.claude/rules/compose-and-deploy.md` holds the database and Redis users, the URLs' passwords and what each container gets.

## Development Workflow

**Step 1 — Start DB, Redis and Mailpit (Terminal 1):**
```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml up
```

**Step 2 — Start backend and worker (Terminal 2):**
```bash
cd backend && ./run_dev.sh
```

**Step 3 — Start frontend (Terminal 3):**
```bash
cd frontend && npm run dev
```

- Frontend: http://localhost:5173
- Backend API: http://localhost:5000/api/health
- Email the worker sent (Mailpit): http://localhost:8025

First-time setup: `cd backend && python -m venv .venv && source .venv/Scripts/activate && pip install -r requirements-dev.txt` (`.venv/Scripts/activate` is the Windows Git Bash path; Linux/macOS use `.venv/bin/activate`) and `cd frontend && npm install`; `./dev-setup.sh` does both (creating the venv only if it is missing, then installing from the locks), in a clone or a new worktree.

Python dependencies: edit `backend/requirements.in` (runtime) or `requirements-dev.in` (tools), then run `backend/lock_deps.sh` (Docker) to regenerate the pinned `.txt` locks. Never edit the `.txt` files by hand. `requirements.in` lists every package the backend's code imports, even one another package brings along (`tests/unit/test_requirements.py`).

## Running Tests

### Backend
```bash
cd backend
./run_tests.sh unit              # Fast, SQLite in-memory, no Docker required
./run_tests.sh integration       # Real MySQL + Redis (spins up docker-compose.test.yml)
./run_tests.sh combined          # All tests with merged coverage report
./run_tests.sh unit --verbose    # Verbose output
./run_tests.sh unit --no-coverage
python export_schemas.py         # After changing a schema: writes the models' JSON Schema for the frontend's types (then npm run api-types there)
ruff check .                     # Lint (errors, quote style, comment and docstring lines of at most 88 characters, no print, commented-out code or TODO, no naive datetimes, eval, subprocess or SQL built from strings, no call to another server outside the files ruff.toml lists (per-file-ignores, one per third party), no HMAC outside `app/utils/keys.py`, no get_jwt_identity or skipped tests, no blind pytest.raises(Exception), no unused noqa; CI fails on any finding, and .github/scripts/check_lint_rules.py plants a case for each rule; CI also runs ruff check ../.github/scripts, whose ruff.toml allows print and subprocess)
mypy                             # Type check, strict, on app/, wait_for_services.py, wsgi.py, worker.py and export_schemas.py (mypy.ini; the tests and migrations are left out); CI fails on any finding, and check_lint_rules.py plants a case for strict mode
```

### Frontend
```bash
cd frontend
npm run lint          # ESLint, typescript-eslint's strict type-checked rules (no any, no @ts-ignore or undescribed @ts-expect-error, no ! assertion, no unhandled promise, no condition the types say never changes), no .js or .jsx file, no console outside tests, e2e and config files, no raw form controls outside FormField, no localStorage outside auth/storage.ts and tests, no form without noValidate, no disabled, data-testid, toHaveClass or dangerouslySetInnerHTML, no TODO or eval, TanStack Query's recommended rules; a warning fails it too (CI fails on any finding)
npm run api-types     # After backend/export_schemas.py: regenerates src/api/schemas.ts, the API's types
npm run typecheck     # tsc -b, strict plus noUncheckedIndexedAccess and the rest of tsconfig.base.json, over three projects: the app (browser APIs only), its unit tests and the tooling and E2E specs (Node too); CI fails on any finding, and src/__tests__/typescriptRules.test.ts plants a case for each setting
npm run test          # Watch mode
npm run test:run      # Run once (CI)
npm run test:coverage
npm run test:e2e      # Playwright against dockerized stack (https://localhost:8443)
npm run test:e2e:ui
npm run test:e2e:debug
```

Playwright reuses an E2E stack that is already running, even one built from older code: after changing app code, or after an interrupted run, take it down first (`docker compose --env-file .env.test -f docker-compose.test.yml --profile e2e down -v`, from the repository root).

### Running a single backend test
```bash
cd backend
source .venv/Scripts/activate   # or .venv/bin/activate on Linux/macOS
pytest tests/unit/auth/test_routes.py::TestClassName::test_method_name -v
```

## Production Build
```bash
docker compose --env-file .env.prod build --pull --provenance=false
docker compose --env-file .env.prod up
```
`--pull` picks up the base images' upstream fixes. `--provenance=false` keeps an unchanged image's ID, so a redeploy recreates only the containers whose image changed (`docs/deployment.md`, "Redeploying"); it stays a flag, since some Compose versions ignore `provenance: false` in the compose file and others refuse the file over it (DECISIONS.md).

How `deploy.sh` deploys is in `.claude/rules/compose-and-deploy.md`.

## Naming Conventions

How each environment's names line up. Production gets the bare name; every other environment adds a suffix.

| Environment | Env file | `APP_ENV` | Config class | Compose project | Database |
|---|---|---|---|---|---|
| Development | `.env.dev` | `development` | `DevelopmentConfig` | `app_dev` | `appdb_dev` |
| Unit tests | none | `unit` | `UnitTestConfig` | none | in-memory SQLite |
| Integration tests | `.env.test` | `integration` | `IntegrationConfig` | `app_test` | `appdb_test` |
| E2E | `.env.test` | `integration`, plus `E2E_MODE=true` | `IntegrationConfig` | `app_test` (`e2e` profile) | `appdb_test` |
| Production | `.env.prod` | `production` | `ProductionConfig` | `app` | `appdb` (set per deployment) |

- **Env vars:** the app reads `DATABASE_URL`, `MIGRATION_DATABASE_URL` and `REDIS_URL`, each with an optional `*_PASSWORD` beside it, and the app `PWNED_PASSWORDS_URL` (production's default is the real API), and the worker `EMAIL_URL` (with `EMAIL_PASSWORD`), `EMAIL_FROM` and `APP_URL` too. The env files hold the parts the compose files and URLs are built from: `DB_*` for the database, `REDIS_PASSWORD` and `REDIS_WORKER_PASSWORD` for Redis (dev and test also spell out `REDIS_WORKER_URL`). `MYSQL_*` appears only inside the compose `db` services, as the MySQL image's own keys.
- **`.env.prod`, not `.env`:** Compose reads a `.env` in the project directory automatically, so production values in a bare `.env` would leak into every dev and test command.
- **Singular for one thing, plural for a collection.** Model classes are singular (`Note`); tables are plural (`notes`). Names that handle one item are singular (`NoteForm`, `NoteCreateRequest`, `NoteResponse`); names that handle many are plural (`NotesList`, `NotesListQuery`, `NotesPage`). A backend feature package takes its API resource's name (`notes` for `/api/notes`) and names its modules by role (`models.py`, `schemas.py`, `routes.py`); test folders mirror the packages, and test files are named after the module they test (`tests/unit/notes/test_schemas.py`).
