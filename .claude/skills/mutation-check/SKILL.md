---
name: mutation-check
description: Prove that new or changed tests can fail, by breaking the code they guard (a mutant) and watching a test catch it. Use after writing a test, a lint rule, a guard script or a hook, and before calling it done. Recipes for the backend, the frontend, lint rules and nginx.
argument-hint: "[backend|frontend|lint|nginx]"
---

# Mutation checks

A test that passes whatever the code does guards nothing (`.claude/rules/tests.md`). For each new test, or each behavior a change guards, make the smallest change to the code that should break it, run the test, see it fail for the right reason, then restore the code. Report each mutant and the test that caught it, and any mutant nothing caught: that is a missing test, or an equivalent mutant (one that changes no behavior), which says so.

Mutants run on a **copy** of the code, never the working tree, unless the recipe says otherwise, so an interrupted run can't leave a mutant behind. Copies go in the session's scratch directory, outside the repository.

## Backend

- Copy `backend/app`, `backend/tests`, `backend/pytest.ini`, `backend/wait_for_services.py` and `backend/export_schemas.py` (the unit tests import both scripts; without them collection fails). `tests/unit/test_export_schemas.py` also reads `frontend/src/api/schemas.json`: copy it to the same relative place, or leave that test out.
- Run the real venv's Python in the copy: `python -B -m pytest <test> -p no:randomly --no-cov`.
- **Stale bytecode:** delete the copy's `__pycache__` folders first, and keep `-B`. A mutant the same size as the original, restored within the same second, leaves a `.pyc` that the next run uses.
- Files are CRLF on a Windows checkout: a mutation pattern must match the file's line endings.

## Frontend

- Copy `frontend/` without `node_modules`, and link the real `node_modules` into the copy (a symlink; a junction on Windows). Leave out `src/features/notes/__tests__/validation.test.ts`, which reads backend source the copy lacks.
- **Clean-up:** remove the link **before** deleting the copy, so the delete can't follow it into the real `node_modules`.
- For a committed branch, `git worktree add <scratch>/x HEAD` gives a full checkout instead of a copy (handy when the mutant needs `remove_examples.py` or the backend); remove the link, then `git worktree remove --force`.
- **E2E in real Chromium:** `ConfirmDialog`'s own `cancelRef.focus()` and `openerRef.focus()` are equivalent mutants, since native `showModal()` focuses the first control and returns focus on close. Mutate `showModal()` to `show()` instead (the Escape check catches it).

## Lint rules, guards and hooks

No copy needed:
- **ESLint:** pipe a planted file through `npx eslint --stdin --stdin-filename src/features/x/y.ts` from `frontend/` (`src/__tests__/eslintRules.test.ts` does the same with `lintText`; a new rule gets a case there).
- **ruff and mypy:** `.github/scripts/check_lint_rules.py` plants each case; a new rule gets a case there.
- **Hedged assertions:** plant them in `tmp_path`, as `tests/unit/test_assertions.py` does.
- **Claude Code hooks:** `.github/scripts/check_claude_hooks.sh` pipes each hook its input. Mutate a copy of the hook in place, run the script, then copy the original back.

## nginx against E2E

With the `app_test` stack up (`docker-stacks.md`: the main checkout only), pipe a mutated copy of the config into the running container, reload, run the one test, then pipe the real file back and reload:

```bash
export MSYS_NO_PATHCONV=1   # Git Bash only: else /etc/... is rewritten to a Windows path
docker exec -i app_test-nginx-1 sh -c 'cat > /etc/nginx/nginx.conf' < <mutated copy>
docker exec app_test-nginx-1 nginx -s reload
cd frontend && npx playwright test -g '<test title>'
docker exec -i app_test-nginx-1 sh -c 'cat > /etc/nginx/nginx.conf' < nginx/nginx.conf
docker exec app_test-nginx-1 nginx -s reload
```

Without `MSYS_NO_PATHCONV=1`, Git Bash once emptied the container's config (the reload refused it). For the platform templates, see the `test-stack` skill's Platform smoke.
