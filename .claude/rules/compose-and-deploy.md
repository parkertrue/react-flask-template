---
paths:
  - "docker-compose*.yml"
  - "deploy.sh"
  - "db/**"
  - ".env*"
  - "backend/Dockerfile"
  - "nginx/Dockerfile"
---

# Compose files and deploys

## Users and secrets

- **Two database users**, created when the bundled MySQL's volume is first created (`db/init/01-app-user.sh`, mounted read-only by every compose file): the app's `DB_USER` with `SELECT, INSERT, UPDATE, DELETE` only, and `DB_MIGRATION_USER`, which owns the schema. Only the one-shot `migrate` service gets the migration user's URL (`MIGRATION_DATABASE_URL`, which wins over `DATABASE_URL` wherever it is set); `run_dev.sh` migrates with it and unsets it before starting the app.
- **Redis** runs with its `default` user disabled. The app connects as ACL user `app`, which may touch only its own keys and no `@dangerous` command, nor any command of the modules the Redis image loads, since `@dangerous` doesn't cover those (`tests/integration/test_redis_acl.py`). The worker connects as `worker`, which may touch only the job queue (`dramatiq`, `dramatiq:*`) and holds one dangerous command, `KEYS`, which the queue's upkeep calls (docs/decisions/deploy-and-infrastructure.md). The ACL is the same in all three compose files (`check_compose.py`).
- Containers get an explicit `environment:` list, never the whole env file. The root password reaches only `db`; `EMAIL_URL` and `EMAIL_FROM` and the mail password only the worker.
- `DATABASE_PASSWORD`, `MIGRATION_DATABASE_PASSWORD` and `REDIS_PASSWORD`, when set, replace their URL's password, for a platform's secrets store; the compose files pass none of them.
- `SECRET_KEY` and every password are required (`:?`) where the backend, `migrate` and the worker use them, so a missing one stops Compose before anything starts (not in the bundled `db` and `redis` services' own copies, which an external service would otherwise have to set).

## The compose files

- Each names its own project (`app_dev`, `app_test`, `app`), so the stacks never share containers or volumes. Dev binds to 127.0.0.1; the test stack uses its own ports (MySQL 3307, Redis 6380, Mailpit 1026/8026), and its `e2e` profile runs the app hardened like production.
- `.github/scripts/check_compose.py` (CI's Compose job) fails when a service's hardening differs from production's or production drifts from the settings it pins: read it before changing a service.
- **Production's choices and why:**
  - MySQL runs without a binary log: nothing reads it, and point-in-time recovery belongs to a managed database.
  - nginx publishes 80 and 443 on IPv4 only: `edge` has no IPv6, and on `[::]` Docker's proxy would relay every IPv6 visitor from the gateway's address, one shared rate-limit bucket (docs/decisions/deploy-and-infrastructure.md).
  - `db` and `redis` run under the `bundled-db` and `bundled-redis` profiles, and every `depends_on` on them is `required: false`, so either can be external.
  - MySQL and Redis sit on an `internal` network nginx cannot reach; the backend, `migrate` and the worker also sit on `edge`, their route out.
  - The backend has a fixed address on `edge` (`.10` of `EDGE_SUBNET_PREFIX`), with Docker's own addresses kept to the top half so none can take it; nginx connects to it without DNS (`nginx/CLAUDE.md`).
  - The backend starts after `migrate` succeeds (`check_compose.py` pins that wait, which a hand-typed `up` relies on).
  - The worker's stop grace period (30s) outlasts its wait for running jobs (25s).
  - Gunicorn runs 2 gthread workers × 4 threads (`WEB_CONCURRENCY`), each hashing at most 2 passwords at once, so a login burst can't take every thread.

## Deploying (`deploy.sh`)

- `deploy.sh <commit>` deploys one commit of `main` on a server: it builds the images in place with `--pull` (no registry: the images never leave the host, docs/decisions/deploy-and-infrastructure.md), brings the bundled `db` and `redis` up to the commit's settings, runs `migrate` first, replaces the backend, then the worker, then nginx, checks `/api/health` through nginx, and brings the previous commit back from its images if the new one does not come up. `--rollback` redeploys the previous commit from its images, building nothing, and records the one it leaves as failed; `--latest`, for a scheduler, deploys the newest commit unless it is deployed or recorded as failed.
- It records the deployed, previous and failed commits in `.env.deploy`, which every later compose command on the server takes after `.env.prod`, and keeps only those two commits' images.
- `migrate` and `worker` have no `build:` of their own and run the image `backend` builds.
- CI's Deploy smoke job (`.github/scripts/smoke_deploy.py`) runs the script through its failure cases: read it before changing the script, and add a case with a new behavior.
