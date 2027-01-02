---
name: add-feature
description: Build a new feature that keeps a user's rows (a table, its API, its page) end to end in the order this template wires one - model and migration, schemas and generated types, routes, backend tests, service and hook, page and wiring points, frontend and E2E tests, the privacy row. Use when adding a feature or renaming notes into one.
argument-hint: "<feature name>"
---

# Adding a feature

The rules every step must meet are in `.claude/rules/feature-backend.md` and `.claude/rules/feature-frontend.md` (they load when you edit the matching files; read both before starting), and where a feature plugs in is README's "Where a feature plugs in". Notes, the example, follows all of them: while it exists, read its code beside each step. This skill is the order, not the rules.

The feature's name follows the naming conventions in `.claude/rules/core.md`: the package takes the API resource's name (plural, `notes` for `/api/notes`), the model is singular.

## 0. Settle its shape

With the user, before any code: what a row holds and each field's limit, which actions there are, the per-user cap, whether the list grows (and so is paginated), what it keeps about people, and whether it calls another server (then `.claude/rules/calling-another-server.md` applies too) or runs a background job (README, "Where a feature plugs in"). Open an issue for it, or work the one that exists (`/issue`).

## 1. Backend

1. **Model** in `backend/app/<feature>/models.py`: columns sized by named constants, the owner foreign key with `ondelete='CASCADE'`, the owner index for a list that grows, the cap constant.
2. **Migration:** generate it as README's "Starting a New App" step 4 says (`flask db migrate -m ... --rev-id <next>_<feature>`), keep only the `op.drop_table` lines in `downgrade()`.
3. **Schemas** in `schemas.py`: request and response models importing the constants, free text through `is_plain_text`. Then `python export_schemas.py` from `backend/` and `npm run api-types` from `frontend/`.
4. **Routes** in `routes.py`: the owner in every query, the 404 for another user's row and an id above `ID_MAX`, the cap's 409, `register_export` for the data download. Register the blueprint in `backend/app/features.py`.
5. **Tests** in `backend/tests/unit/<feature>/`, another user's row among them; integration tests in `backend/tests/integration/<feature>/` only for what needs real MySQL or Redis. `./run_tests.sh unit` passes with the package at 95% coverage on its own.

## 2. Frontend

1. **Service and hook** in `frontend/src/features/<feature>/`: each body `satisfies` its generated type; a TanStack Query hook patching changes into the cache.
2. **Validators** mirroring the backend's limits, tested with `backendConstant`; every error code the backend sends in `ERROR_CODES`.
3. **Page and components:** fields through `FormField`, `TextAreaField` or `SelectField`, outcomes on one `role="status"` line, `ConfirmDialog` before anything that cannot be undone.
4. **Wiring points:** the route in `src/routes.tsx` (and `src/__tests__/routes.test.tsx`), the links in `Navbar.tsx` and `HomePage.tsx` and their tests, and `AFTER_LOGIN_PATH` if logging in should lead there.
5. **Tests** in the feature's `__tests__/`, fixtures in `__tests__/fixtures.ts`; `npm run test:run` passes with the folder at 95%.

## 3. E2E and docs

1. An E2E spec in `frontend/e2e/` for its journeys, with `expectNoViolations` on each page and its busy and failed states, `expectReflow`, `expectVisibleFocus` and `expectTargetSize`. It runs from the main checkout only (`.claude/rules/docker-stacks.md`).
2. A row in `docs/personal-data.md`'s table for what it keeps about people, and the privacy notice if it sends data to another service.
3. If it is the template itself gaining a feature (not an app built from it), `.github/scripts/remove_examples.py` and the Scaffold job must still pass.

## 4. Before calling it done

- `/mutation-check` the new tests.
- `/run-app` on the new page: it looks right at the phone and the desktop width (`frontend/CLAUDE.md`, "Phone and desktop").
- `./ci-local.sh --quick` in a worktree, `./ci-local.sh` (integration and E2E) in the main checkout.
- Open the PR with what was verified and what was not.
