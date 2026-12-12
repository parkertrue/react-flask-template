---
paths:
  - "backend/tests/**"
  - "frontend/src/**/__tests__/**"
  - "frontend/src/test/**"
  - "frontend/e2e/**"
  - ".github/scripts/remove_examples.py"
---

# Tests

Shared tests (auth, errors, the api client, E2E sessions) use `/account` and `/api/account` as their logged-in route, never a feature's, so replacing a feature leaves them green; only the wiring points' tests (`routes.test.tsx`, `Navbar`, `HomePage`) name one. CI's Scaffold job holds that line: `.github/scripts/remove_examples.py` deletes notes and the health demo, rewires the wiring points (README, "Where a feature plugs in") to the account page, the job regenerates the API types, and lint and both unit suites must pass on the result. It also renames the app (README step 5's three files), so no code or test leans on the template's name. Edit the script along with a wiring point; never make it touch any other file, which would mean shared code depends on an example. Every assertion must be able to fail: never accept a set of statuses (`in [400, 422]`), assert behind an `if`, or wrap an `assert` in `try/except`. Pin the one answer the code gives. `tests/unit/test_assertions.py` (backend) and the `vitest/` and `playwright/` lint rules in `eslint.config.js` (frontend) refuse an assertion that may not run (behind an `if` or a `while`, in a `try`/`catch`; the backend's also under `match` or `suppress`; the frontend's in shared helpers and a spec's own functions too, `NO_CONDITIONAL_EXPECT`), a test that branches (a run checks one path only), an assert on a constant (`assert True`, `expect(true)`), a test that asserts nothing, and a skipped or focused test (ruff bans `pytest.skip` and `xfail`). The backend's refuses an assert that accepts several answers (`a or b`, `in (400, 422)`), in a `conftest.py` too, and a test whose every assert passes for almost any value (`is not None`, `isinstance`, a bare name); the frontend's refuses those matchers outright in unit and E2E tests (`WEAK_MATCHERS`: `toBeDefined`, `toBeTruthy`, `toBeOneOf`, ...), and `expect([400, 422]).toContain(x)` `expect(a || b)` and `expect(c ? a : b)` in unit and E2E tests and their shared helpers (`src/test/`, `e2e/helpers.ts`) alike. Mutation-check a new test (break the code, watch it fail) before trusting it.
