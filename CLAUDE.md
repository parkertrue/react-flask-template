# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

A full-stack application template: React (Vite) frontend, Flask backend, MySQL database, Redis (refresh tokens, rate limits and the job queue), a worker that runs slow jobs such as sending email, Nginx reverse proxy. Three Docker Compose environments: dev, test, and production, where MySQL and Redis are bundled containers or external services (managed ones such as RDS and ElastiCache). The same two images (backend, nginx) also run on a container platform (`docs/deployment.md`, "Deploying to a Platform").

It ships with **auth** (sign-up through an emailed link, login/logout/refresh with rotating refresh tokens) and a minimal **notes** CRUD feature (list, create, edit in place, delete). The notes feature is a deliberately thin vertical slice — model, schema, routes, service, hook, components, tests — meant to be **replaced** by whatever the real app is. Use it as the worked example of how a feature is wired end to end, then rename it into the first real feature or delete it (README, "Starting a New App").

## Where the rest lives

This file holds what every session needs. The rest loads when it applies:
- `.claude/rules/core.md` (always loaded): environment setup, the dev workflow, the test, lint and build commands, naming conventions.
- Nested `CLAUDE.md` files, read when Claude works in their folder: `backend/`, `backend/app/{auth,account,utils,notes}/`, `backend/tests/`, `frontend/`, `frontend/src/{auth,pages}/`, `frontend/e2e/`, `nginx/`.
- `.claude/rules/*.md` with `paths:`, read when Claude works on a matching file: building a feature (`feature-backend.md`, `feature-frontend.md`), schemas and the generated types, calling another server, accessibility, tests, compose and deploy, CI.

## Architecture

### Request Flow
Browser → Nginx (port 80/443) → static React assets or `/api/*` proxied to Flask (Gunicorn) → MySQL/Redis

## Audits

Skills in `.claude/skills/` that audit the template, run on demand only, never automatically. Each check runs in its own subagent, changes nothing, and writes its findings to `temp/audits/YYYY-MM-DD-<check>.md`, comparing them with its previous report. Each report also proposes the PRs that would fix every finding, nits included, the decisions the user must make, and where each finding is to be recorded (`OPEN-ISSUES.md` or `DECISIONS.md`), which the main conversation does once the user approves.

The checks and the shared material are listed in `.claude/skills/audit/SKILL.md`. What is yours alone (your servers, the current state, how you work) goes in a gitignored `CLAUDE.local.md`, which every session loads, and your machine's quirks in a rule under `~/.claude/rules/`; README's "One-Time Setup" says how to set them up. When a finding is kept on purpose, record it in `DECISIONS.md`; when a finding could be caught mechanically, add the lint rule, test or CI job instead of more prompt text.

## Starting a New App From This Template

The steps live in `README.md`, "Starting a New App From This Template" (one copy, so the two documents cannot drift). Follow them in order.
