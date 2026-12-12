# Core: setup, commands, naming

## Environment Setup

`.env.dev` and `.env.test` are committed with throwaway values (dev services bind to 127.0.0.1 only), so dev and test run as cloned. Only `.env.prod` is gitignored (with `.env.deploy`, which `deploy.sh` writes): copy it from `.env.prod.example`, which lists the per-deployment values; hosts, ports and `APP_ENV` are fixed in the compose files. The app reads one URL per service, `DATABASE_URL` and `REDIS_URL`, which `docker-compose.yml` builds from those parts unless `.env.prod` sets the URL itself. `FLASK_DEBUG=0 ./run_dev.sh` overrides the dev file's debug setting for one run. Unit tests need no env file.

The database and Redis users and what each container gets: `.claude/rules/compose-and-deploy.md`.

## Development Workflow

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml up   # Terminal 1: DB, Redis, Mailpit
cd backend && ./run_dev.sh                                         # Terminal 2: backend and worker
cd frontend && npm run dev                                         # Terminal 3: frontend
```

Frontend http://localhost:5173, backend http://localhost:5000/api/health, email the worker sent (Mailpit) http://localhost:8025.

First-time setup, in a clone or a new worktree: `./dev-setup.sh` (creates `backend/.venv` if missing and installs both sides from the locks). The venv activates with `source .venv/Scripts/activate` in Windows Git Bash, `.venv/bin/activate` elsewhere.

## Running Tests and Checks

```bash
cd backend
./run_tests.sh unit              # Fast, SQLite in-memory, no Docker required
./run_tests.sh integration       # Real MySQL + Redis (spins up docker-compose.test.yml)
./run_tests.sh combined          # All tests with merged coverage report
./run_tests.sh unit --verbose    # or --no-coverage
pytest tests/unit/auth/test_routes.py::TestClassName::test_method_name -v   # one test, venv active
python export_schemas.py         # After changing a schema (then npm run api-types in frontend/)
ruff check .                     # Lint; the rules are in ruff.toml
mypy                             # Strict type check (mypy.ini)
```

```bash
cd frontend
npm run lint          # ESLint; the rules are in eslint.config.js, and a warning fails too
npm run api-types     # After backend/export_schemas.py: regenerates src/api/schemas.ts
npm run typecheck     # tsc -b over the app, its unit tests and the tooling and E2E specs
npm run test          # Watch mode; test:run once, test:coverage with thresholds
npm run test:e2e      # Playwright against the dockerized stack (https://localhost:8443); :ui, :debug
```

CI fails on any lint or type finding. Each lint rule and type setting has a planted case that proves it fires (`.github/scripts/check_lint_rules.py`, `src/__tests__/eslintRules.test.ts`, `src/__tests__/typescriptRules.test.ts`): add one with a new rule.

Claude Code's hooks (`.claude/settings.json`, scripts in `.claude/hooks/`) run the same tools as you work: each edited file is linted with `--fix` and what is left is reported back; before a turn ends, `mypy` or `npm run typecheck` runs on the side with uncommitted changes and sends Claude back once on an error; and a Bash command naming `.env.prod`, `.env.deploy` or `privkey.pem`, running `deploy.sh`, or running `docker compose` on the production file asks first, even in auto mode. They skip a checkout without `./dev-setup.sh`'s tools. `.github/scripts/check_claude_hooks.sh` proves each on planted cases: run it after changing a hook.

`./ci-local.sh` runs every CI job on the working tree (`--quick` skips the Docker stacks, `--smoke` adds both smoke jobs); it is the everyday check before pushing.

Playwright reuses an E2E stack that is already running, even one built from older code: after changing app code, or after an interrupted run, take it down first (`docker compose --env-file .env.test -f docker-compose.test.yml --profile e2e down -v`, from the repository root).

## Production Build
```bash
docker compose --env-file .env.prod build --pull --provenance=false
docker compose --env-file .env.prod up
```
`--pull` picks up the base images' upstream fixes. `--provenance=false` keeps an unchanged image's ID, so a redeploy recreates only the containers whose image changed; it stays a flag, since some Compose versions ignore `provenance: false` in the compose file and others refuse the file over it (docs/decisions/deploy-and-infrastructure.md). On a server, deploy with `deploy.sh` (`.claude/rules/compose-and-deploy.md`).

## Naming Conventions

Production gets the bare name; every other environment adds a suffix.

| Environment | Env file | `APP_ENV` | Config class | Compose project | Database |
|---|---|---|---|---|---|
| Development | `.env.dev` | `development` | `DevelopmentConfig` | `app_dev` | `appdb_dev` |
| Unit tests | none | `unit` | `UnitTestConfig` | none | in-memory SQLite |
| Integration tests | `.env.test` | `integration` | `IntegrationConfig` | `app_test` | `appdb_test` |
| E2E | `.env.test` | `integration`, plus `E2E_MODE=true` | `IntegrationConfig` | `app_test` (`e2e` profile) | `appdb_test` |
| Production | `.env.prod` | `production` | `ProductionConfig` | `app` | `appdb` (set per deployment) |

- **`.env.prod`, not `.env`:** Compose reads a `.env` in the project directory automatically, so production values in a bare `.env` would leak into every dev and test command.
- **`MYSQL_*`** appears only inside the compose `db` services, as the MySQL image's own keys; the env files use `DB_*`.
- **Singular for one thing, plural for a collection.** Model classes are singular (`Note`); tables are plural (`notes`). Names that handle one item are singular (`NoteForm`, `NoteCreateRequest`, `NoteResponse`); names that handle many are plural (`NotesList`, `NotesListQuery`, `NotesPage`). A backend feature package takes its API resource's name (`notes` for `/api/notes`) and names its modules by role (`models.py`, `schemas.py`, `routes.py`); test folders mirror the packages, and test files are named after the module they test (`tests/unit/notes/test_schemas.py`).
