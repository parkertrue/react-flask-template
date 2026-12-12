# CLAUDE.md

## Project Overview

A full-stack application template: React (Vite) frontend, Flask backend, MySQL database, Redis (refresh tokens, rate limits and the job queue), a worker that runs slow jobs such as sending email, Nginx reverse proxy. Three Docker Compose environments: dev, test, and production, where MySQL and Redis are bundled containers or external services (managed ones such as RDS and ElastiCache). The same two images (backend, nginx) also run on a container platform (`docs/deployment.md`, "Deploying to a Platform").

It ships with **auth** (sign-up through an emailed link, login/logout/refresh with rotating refresh tokens) and a minimal **notes** CRUD feature. Notes is a deliberately thin vertical slice meant to be **replaced** by the real app: use it as the worked example of how a feature is wired end to end, then rename it into the first real feature or delete it (README, "Starting a New App").

Request flow: Browser → Nginx (port 80/443) → static React assets or `/api/*` proxied to Flask (Gunicorn) → MySQL/Redis.

## Where the rest lives

This file holds what every session needs. The rest loads when it applies:
- `.claude/rules/core.md` (always loaded): environment setup, the dev workflow, the test, lint and build commands, naming conventions.
- Nested `CLAUDE.md` files, read when Claude works in their folder: `backend/`, `backend/app/{auth,account,utils,notes}/`, `backend/tests/`, `frontend/`, `frontend/src/{auth,pages}/`, `frontend/e2e/`, `nginx/`.
- `.claude/rules/*.md` with `paths:`, read when Claude works on a matching file: building a feature (`feature-backend.md`, `feature-frontend.md`), schemas and the generated types, calling another server, accessibility, tests, compose and deploy, CI.

These files state rules, reasons, pitfalls and the tests that enforce them, not what the code already says: read the code for that.

## Audits

Skills in `.claude/skills/` audit the template, on demand only, never automatically (`.claude/skills/audit/SKILL.md` lists them). Each check runs in its own subagent, changes nothing, writes its findings to `temp/audits/YYYY-MM-DD-<check>.md`, and proposes the PRs that would fix them and where each finding is to be recorded (`OPEN-ISSUES.md` or `docs/decisions/`), which the main conversation does once the user approves.

When a finding is kept on purpose, record it in its area's file under `docs/decisions/`; when a finding could be caught mechanically, add the lint rule, test or CI job instead of more prompt text. What is yours alone (your servers, the current state, how you work) goes in a gitignored `CLAUDE.local.md`, and your machine's quirks in a rule under `~/.claude/rules/` (README, "One-Time Setup").

## Starting a New App From This Template

The steps live in `README.md`, "Starting a New App From This Template" (one copy, so the two documents cannot drift). Follow them in order.
