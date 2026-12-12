---
paths:
  - "frontend/src/**/__tests__/**"
  - "frontend/src/test/**"
---

# Frontend unit tests

Vitest + jsdom. Shared helpers live in `src/test/`; a feature keeps its own fixtures in `__tests__/fixtures.ts`.

- **Services:** most tests `vi.mock` the service modules (`vi.mocked(fn)`). `api/__tests__/api.test.ts` and `test/integration/auth-flow.test.tsx` run MSW against the real Axios client through `setupMswServer`, which fails any unhandled request (MSW alone only logs it).
- **Fake responses** come from `src/test/fixtures.ts`. A failed request is `httpError(status, body)`, a real `AxiosError`, since `errorResponse` reads nothing else; `errorBody` refuses an error code the backend never sends, at compile time and at run time.
- **A backend limit** is read with `backendConstant(file, name)`, never copied into the test as a number.
- **Rendering:** anything that routes renders with `renderRoutes` (a memory data router inside the real `AuthProvider`, with a fresh query cache); code that queries outside it uses `queryWrapper()`. `signIn()` makes a session: tests use the real `localStorage` (cleared after each test), never a mocked `storage`.
- **Strictness:** mocks are reset before every test, tests run in a shuffled order (replay with `--sequence.seed=<seed>`), and a state update outside `act()` fails the test, which means it asserted before the page settled: await the final state with `findBy*` or `waitFor`. `src/test/setup.ts` also stands in for the `<dialog>` methods jsdom lacks.
- **What to test:** what the user sees and does (roles, labels, text, outcomes), not class names, markup structure or `data-testid` (production markup has none). Prefer one table-driven `it.each` to a near-copy per case.
- **Coverage:** 95% (`vite.config.ts`) over all of `src/` and again for every folder, each feature folder and the root files, so a new feature cannot hide its gaps in the total; test code counts toward none of them.

## Pitfalls

- **TanStack Query under fake timers:** a query's result reaches React through a `setTimeout(0)` set after the fetch settles, which runs only on a later millisecond (`useHealth.test.ts`'s `advance` steps 1 ms past). `useMutation`'s `isPending` clears before the caller's code after `mutateAsync` runs, so a form that resets itself keeps its own busy flag (#144).
- **Typed lint cases:** a typed lint case in `eslintRules.test.ts` must use a real file's path (the project service ignores made-up ones) (#148).
