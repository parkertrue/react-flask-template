# CLAUDE.md

## Project Overview

A full-stack application template: React (Vite) frontend, Flask backend, MySQL database, Redis (refresh tokens, rate limits and the job queue), a worker that runs slow jobs such as sending email, Nginx reverse proxy. Three Docker Compose environments: dev, test, and production, where MySQL and Redis are bundled containers or external services (managed ones such as RDS and ElastiCache). The same two images (backend, nginx) also run on a container platform (`docs/deployment.md`, "Deploying to a Platform").

It ships with **auth** (sign-up through an emailed link, login/logout/refresh with rotating refresh tokens) and a minimal **notes** CRUD feature. Notes is a deliberately thin vertical slice meant to be **replaced** by the real app: use it as the worked example of how a feature is wired end to end, then rename it into the first real feature or delete it (README, "Starting a New App").

Request flow: Browser → Nginx (port 80/443) → static React assets or `/api/*` proxied to Flask (Gunicorn) → MySQL/Redis.

## Where the rest lives

This file holds what every session needs. The rest loads when it applies:
- `.claude/rules/core.md` (always loaded): environment setup, the dev workflow, the test, lint and build commands, naming conventions.
- `.claude/rules/docker-stacks.md` (always loaded): only the main checkout starts Docker stacks.
- Nested `CLAUDE.md` files, read when Claude works in their folder: `backend/`, `backend/app/{auth,account,utils,notes}/`, `backend/tests/`, `frontend/`, `frontend/src/{auth,pages}/`, `frontend/e2e/`, `nginx/`.
- `.claude/rules/*.md` with `paths:`, read when Claude works on a matching file: building a feature (`feature-backend.md`, `feature-frontend.md`), schemas and the generated types, calling another server, accessibility, tests, compose and deploy, CI.
- Skills in `.claude/skills/`, loaded when their task comes up: `mutation-check` (proving a test can fail), `test-stack` (E2E stack reuse, drills, smoke runs), `add-feature` (a new feature in wiring order), `run-app` (the dev stack in a real browser, screenshots), and the audits below. Only the user starts `/issue <N>`, `/start-new-app` and `/take-template-fixes`.
- `.claude/settings.json`: the shared permissions and hooks (lint each edited file, type-check before a turn ends, ask before production commands), described in `core.md`.

These files state rules, reasons, pitfalls and the tests that enforce them, not what the code already says: read the code for that.

## Issues

Open work (bugs, features, audit findings, questions to settle) is a GitHub issue, read and written with `gh`. An issue's body is its spec: what, why, and how we will know it is done; for anything non-trivial, interview the user and write the body before work starts. Create, edit, comment on or close an issue only once the user approves. Before acting on one, decide with the user what to fix, what to record in `docs/decisions/` as a deliberate trade-off, and what to leave. A pull request closes its issue with `Closes #N` in its description. `/issue <N>` works one issue from spec to pull request in its own worktree. What every deployment does before real users arrive is a checklist, not issues: `docs/deployment.md`, "Before Going Live".

## Audits

Skills in `.claude/skills/` audit the template, on demand only, never automatically (`.claude/skills/audit/SKILL.md` lists them). Each check runs in its own subagent, changes nothing, writes its findings to `temp/audits/YYYY-MM-DD-<check>.md`, and proposes the PRs that would fix them and where each finding is to be recorded (an issue or `docs/decisions/`), which the main conversation does once the user approves.

When a finding is kept on purpose, record it in its area's file under `docs/decisions/`; when a finding could be caught mechanically, add the lint rule, test or CI job instead of more prompt text. What is yours alone (your servers, the current state, how you work) goes in a gitignored `CLAUDE.local.md`, and your machine's quirks in a rule under `~/.claude/rules/` (README, "One-Time Setup").

## Starting a New App From This Template

The steps live in `README.md`, "Starting a New App From This Template" (one copy, so the two documents cannot drift). Follow them in order.
