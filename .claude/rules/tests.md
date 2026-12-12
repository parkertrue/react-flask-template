---
paths:
  - "backend/tests/**"
  - "frontend/src/**/__tests__/**"
  - "frontend/src/test/**"
  - "frontend/e2e/**"
  - ".github/scripts/remove_examples.py"
---

# Tests

## Shared tests never lean on an example

Shared tests (auth, errors, the api client, E2E sessions) use `/account` and `/api/account` as their logged-in route, never a feature's, so replacing a feature leaves them green; only the wiring points' tests (`routes.test.tsx`, `Navbar`, `HomePage`) name one. CI's Scaffold job holds that line: `.github/scripts/remove_examples.py` deletes notes and the health demo, rewires the wiring points (README, "Where a feature plugs in"), renames the app, and lint and both unit suites must pass on the result. Edit the script along with a wiring point; never make it touch any other file, which would mean shared code depends on an example.

## Every assertion must be able to fail

- Never accept a set of answers (`in [400, 422]`, `a or b`), assert behind an `if`, or wrap an assert in `try/except`. Pin the one answer the code gives.
- `tests/unit/test_assertions.py` (backend) and the `vitest/` and `playwright/` lint rules in `eslint.config.js` (frontend) refuse an assertion that may not run, a test that branches, an assert on a constant, a test that asserts nothing, an assert that passes for almost any value (`is not None`, `toBeDefined`, `toBeTruthy`, ...), and a skipped or focused test. The frontend's rules cover shared helpers (`src/test/`, `e2e/helpers.ts`) too.
- Mutation-check a new test (break the code, watch it fail) before trusting it.
