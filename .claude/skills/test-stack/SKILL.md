---
name: test-stack
description: Run and debug the Docker test stacks beyond the plain commands - E2E stack reuse and clean-up, suites that fail without an obvious cause, outage and production-config drills, the Platform and Deploy smokes locally, one-off containers, an external-service TLS drill, and probing the MySQL init script. Use before running E2E or a smoke after a code change, when a suite fails oddly, or to drill an outage.
argument-hint: "[e2e|flaky|drills|smoke|external]"
---

# The test stacks, drills and smoke runs

The plain commands are in `.claude/rules/core.md`. Docker stacks run from the main checkout only (`.claude/rules/docker-stacks.md`).

## E2E

- **Playwright reuses a running `app_test` stack**, which serves the build it was started with. After a code change, and after an interrupted run, take it down first, and again afterwards: `docker compose --env-file .env.test -f docker-compose.test.yml --profile e2e down -v`, from the repository root.
- **Clean-up after a run:** remove the `app_test-*` images and `frontend/{coverage,test-results,playwright-report}`. Leave `backend/htmlcov` (the developer's own) and the `app_dev` containers alone.

## A suite that fails without an obvious cause

- First check another checkout isn't using the same stack (`docker-stacks.md` has the `docker events` command).
- Before rerunning, keep the full output (unfiltered) and the seed, and replay with Vitest's `--sequence.seed` or pytest's `--randomly-seed`.
- A cold Vite cache under coverage makes the first test in a file slow; `findBy*` already waits 3 s (`asyncUtilTimeout`), so if one still times out, look further.

## Outage drills on the E2E stack

- Its backend runs `IntegrationConfig`, where rate limits are off, so the limiter never touches Redis. To drill the limiter, recreate the stack with a scratch override file that sets the backend's `APP_ENV: production` (the `.env.test` values pass its checks).
- Its db is tmpfs: restarting it wipes the schema, and every request then answers 500 (table missing) until the stack is recreated.

## Production-config drills

`/audit-recovery` runs the production compose file as its own project (`-p app_audit`) with a scratch env file copied from `.env.prod.example`; its report's driver and drill table show how.
- Keep the copy's `COMPOSE_PROFILES` line: without it `db` and `redis` don't start.
- Replace its email placeholders, or the worker refuses to start: `EMAIL_URL=smtps://x:y@smtp.invalid` and an `EMAIL_FROM` not on `example.com`, as `smoke_deploy.py` does.
- Give it its own `EDGE_SUBNET_PREFIX` (for example `10.217.9`), and bind nginx to 127.0.0.1 with an override (`ports: !override`).
- A probe of the bare IP must send SNI `localhost`, or the catch-all server refuses the handshake.
- **One-off containers:** `docker compose run backend` fails while a backend runs ("Address already in use": its fixed `edge` address). Use the same image and entrypoint as `run --rm --no-deps migrate <cmd>`, overriding env with `-e`.

## External-service drill (managed MySQL and Redis over TLS)

- A scratch Compose project runs MySQL (`--require-secure-transport=ON`, `--ssl-ca/cert/key`) and Redis (`--port 0 --tls-port 6379`), with certificates from a throwaway openssl CA whose SANs are `extdb.test` and `extredis.test`, published on 127.0.0.1.
- The production stack (its own `-p`, `COMPOSE_PROFILES=` empty, its own `EDGE_SUBNET_PREFIX`, nginx on a spare 127.0.0.1 port) reaches them through an override giving `migrate` and `backend` `extra_hosts: "<name>:host-gateway"`, with the CA mounted read-only at the URLs' `ssl_ca` / `ssl_ca_certs` path.
- Prove TLS from the server's side: `performance_schema.status_by_thread`'s `Ssl_version` for the app's user.

## Smoke runs locally

- **Platform smoke:** `docker compose --env-file .env.test -f docker-compose.test.yml -f .github/smoke/platform.yml --profile platform up -d --build --wait`, then `python .github/scripts/smoke_platform.py`; tear down with `--profile platform --profile e2e down -v`.
  - It shares the `app_test` project with E2E: not both at once.
  - On Docker Desktop nginx sees requests from the backend container's own address (in the test subnet); on Linux, from the gateway.
  - To mutation-check a template, mount a changed copy over `/etc/nginx/servers/...` with a scratch override and `up --force-recreate --no-deps platform-nginx` (without `--force-recreate`, Compose keeps the old container).
- **Deploy smoke:** `python -B .github/scripts/smoke_deploy.py` (several minutes; ports 80 and 443 free). On Windows, redirecting its output to a file needs `PYTHONIOENCODING=utf-8`.
  - To mutation-check `deploy.sh`: back it up outside the repo, mutate the working tree's copy (the smoke copies the working tree), run, and restore it. Several mutants can run one after another in one background loop that restores the file at the end.
  - CI's BuildKit keeps base images out of `docker image ls`, so a smoke step that tags one must `docker pull` it first.
  - `smoke_deploy.py` hard-codes the `db` and `worker` services' command lines: change them together.

## The MySQL init script

Files bind-mounted from Windows are executable, so the MySQL image *runs* `db/init/01-app-user.sh` there; on Linux (CI, servers) it *sources* it. To test the sourced path on Windows, copy the script into a volume with mode 644 (an `alpine` helper container) and mount that.

## `remove_examples.py`

`.github/scripts/remove_examples.py` takes no options: any run, `--help` included, deletes the examples from the working tree at once. Run it only in a copy or a scratch worktree, or restore with `git checkout -- .` afterwards.
