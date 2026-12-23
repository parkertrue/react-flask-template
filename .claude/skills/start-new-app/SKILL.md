---
name: start-new-app
description: Turn a fresh clone of this template into a new app - settle what it is, then walk README's "Starting a New App From This Template" one step at a time, including the Claude files and the issues for "Before Going Live".
disable-model-invocation: true
---

# /start-new-app

Run in the new app's clone, after README's "Your own repository" (the app's own GitHub repository as `origin`, the template as the `template` remote). README's "Starting a New App From This Template" is the one copy of the steps: read it now and follow it in order. This skill adds what README leaves to the developer, and a check after each step. If the repository is private, first set up its `next` branch (README, "Batching pull requests"). Work on a branch and open one PR per step or two, each passing `./ci-local.sh --quick`.

## Before step 1: a current clone

`gh pr list --repo parkertrue/react-flask-template --author app/dependabot` lists nothing. If it lists any, ask the user to merge or close them on the template first, then bring the clone level (`git fetch template && git merge template/main`), or its own Dependabot opens the same updates again.

## Before step 1: what the app is

Interview the user, one question at a time: what the app does, who uses it, and its first feature (the fields, actions and limits the `add-feature` skill's step 0 asks for). Write it down as the README's opening paragraph and propose a GitHub issue for each piece of work that comes out of it, opening each only once the user approves.

## Steps 1-5, with their checks

- **1. Names:** after renaming, `docker compose --env-file .env.dev -f docker-compose.dev.yml config` and the test file's show the new project names, and README's `git grep` for the template's names prints nothing: it covers every tracked file but README, the Claude rules and skills included.
- **2. Notes:** follow the `add-feature` skill for the first feature, whether renaming notes or building from scratch. When notes goes, `backend/app/notes/CLAUDE.md` goes with it. Remove the Scaffold check everywhere README lists, in one change. Then stage it (`git add -A`: `check_claude_files.py` reads the files git tracks, so an unstaged deletion still counts as there), and `python .github/scripts/check_claude_files.py` and `./ci-local.sh --quick` pass.
- **3. API-status demo:** `npm run lint` and `npm run test:run` pass after it goes.
- **4. Migration:** `./run_tests.sh integration` (its `test_migrations.py`) passes, from the main checkout.
- **5. The name:** the test that compares the three `APP_NAME`s passes; the favicon is the app's own.

## Step 6: the Claude files

README's step 6 says to rewrite the docs for the app. For the Claude files:
- **Rewrite** the root `CLAUDE.md` (what this app is, its top rules) and each nested `CLAUDE.md` for the app's own code; delete those for code that went.
- **Keep** `.claude/rules/feature-backend.md` and `feature-frontend.md` (their examples pointing at the app's first feature), `docker-stacks.md`, `core.md` (with the app's names), and the other rules while the code they describe stays. A rule's `paths:` must still match files, which `check_claude_files.py` checks.
- **Keep** `.claude/settings.json`, `.claude/hooks/` and `.github/scripts/check_claude_hooks.sh`, the `mutation-check`, `test-stack`, `add-feature`, `issue`, `run-app` and `take-template-fixes` skills, and the audits, without `audit-scaffold` (README says what to edit with it). This skill goes too: it is for the template's clones only.
- **The developer's own:** a gitignored `CLAUDE.local.md` (README's "One-Time Setup" says what goes in it).
- `.github/scripts/check_build_pull.py`, `check_decision_refs.py`, `check_skill_frontmatter.py` and `check_claude_files.py` pass.

Then README's last part of step 6: one issue in the app's repository for each item of `docs/deployment.md`'s "Before Going Live" that applies to it. List them for the user first, and open each only once they approve; the checklist stays in `docs/deployment.md` as the reference.

## Step 7 and after

- The legal pages and `docs/personal-data.md`'s "Before launch" list are the user's to decide: propose, don't publish.
- Finish with `./ci-local.sh` in the main checkout and the PR's CI green, then set up the repository as README's "Continuous Integration" says (the user does the settings).
