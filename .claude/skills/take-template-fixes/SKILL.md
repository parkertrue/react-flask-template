---
name: take-template-fixes
description: Merge the template's later commits into an app built from it - see what is new, merge on a branch, resolve each conflict by kind (deleted, rewritten, lock files, migrations, the Claude files), regenerate, check, and open a pull request.
disable-model-invocation: true
---

# /take-template-fixes

Run in an app built from this template, with the template as the `template` remote (README, "Starting a New App From This Template", "Your own repository"). README's "Taking Template Fixes" is the procedure: read it now and follow it. This skill adds the Claude files and the checks.

## 1. What is new

`git fetch template`, then `git log --oneline main..template/main`. Show the user the list, marking every `fix:` commit (merge those soon) and anything touching auth, config or dependencies. Then, on a branch (`template-update`, from `next` if `origin` has it), `git merge template/main`.

## 2. Conflicts, by kind

README lists the kinds: a file the app deleted, a file it rewrote, the lock files, a migration. For each conflicted file, say which kind it is and how it was resolved. For the Claude files:
- **`.claude/settings.json`:** take the template's hooks; keep the app's own permissions (a union of both allow and deny lists).
- **`.claude/hooks/`, `.github/scripts/check_claude_hooks.sh`, and the `mutation-check`, `test-stack`, `issue` and `run-app` skills:** take the template's unless the app changed them; if it did, carry the template's change into the app's version.
- **The `CLAUDE.md` files, `.claude/rules/`, the audits and `add-feature`** (the app rewrote them): read what the template changed, `git log -p HEAD..template/main -- <file>`, and carry over what applies to the app. A rule's `paths:` must still match the app's files (`check_claude_files.py` checks).
- **`docs/decisions/`:** add the template's new entries that apply to the app.
- **A skill or rule the app deleted** (`audit-scaffold`, `start-new-app`): `git rm` it.

Never resolve a conflict by taking one side wholesale without reading the other.

## 3. Regenerate and check

- The API's types: `python export_schemas.py` from `backend/`, `npm run api-types` from `frontend/`.
- A lock file kept with `--ours`: regenerate it (`backend/lock_deps.sh`, or `npm install` in `frontend/`).
- The template's own project and database names, which a merged rule or skill can bring back: `git grep -nwE 'app(_|db_)(dev|test|audit)|app[d]b' -- ':!README.md'` prints nothing.
- `./ci-local.sh` from the main checkout (`.claude/rules/docker-stacks.md`), `--smoke` too when the merge touched compose, nginx, `deploy.sh` or the Dockerfiles.

## 4. The pull request

Open one PR for the merge, into `next` if `origin` has it (a merge commit; never squash it, or the next merge finds no shared history). Its description lists the template commits taken, each conflict and how it was resolved, and what was verified. The merge waits for the user's approval.
