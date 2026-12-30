# Frontend (`frontend/src/`)

`src/auth/`, `src/pages/` and `e2e/` have their own `CLAUDE.md`. Accessibility: `.claude/rules/accessibility.md`; unit tests: `.claude/rules/tests-frontend.md`; a new feature: `.claude/rules/feature-frontend.md`.

## Structure and imports

- Organized by feature. Imports point one way: `routes.tsx` and `pages/` use `features/`, and both use the shared folders (`auth/`, `api/`, `components/`, `utils/`); shared code never imports a feature, and features never import each other.
- Import across folders with the `@/` alias for `src/` and within a folder with `./`, never `../../`. `eslint.config.js` enforces all of this (its local `relative-within-folder` rule), and `src/__tests__/eslintRules.test.ts` checks every rule there on planted code.
- TypeScript, strict, over three projects: the app (browser APIs alone, so a Node API in app code fails), its unit tests, and the tooling and E2E specs; shared settings in `tsconfig.base.json`. Lint refuses a `.js` or `.jsx` file, which tsc would skip.
- Prefer a React or React Router built-in to hand-written code whenever one fits.
- `features/` holds one folder per feature (service, hook, page, components, CSS, tests), so removing one is deleting a folder plus its route; `health/` is the home page's API-status demo, removable like notes.

## Routing (`main.tsx`, `routes.tsx`)

`ProtectedRoute` and `GuestRoute` are pathless parent routes: nest a page under one to guard it. Each route level has an `errorElement`, so a page that throws shows an error under the navbar instead of a blank screen.

## `appInfo.ts`

The one file a new app fills in: `APP_NAME` (the app's one name), `APP_TAGLINE`, `OPERATOR` (shown on the legal pages; placeholders until launch, `docs/personal-data.md`) and `TERMS_VERSION`, mirroring the backend's. Tests build their expected text from the name. `src/__tests__/appInfo.test.ts` checks that the name matches `index.html`'s `<title>` and the backend's `APP_NAME` and is written in no other source or test file, that `TERMS_VERSION` is the backend's, and that `security.txt`'s contact and expiry are current.

## Server data (`api/`)

- All backend calls go through the Axios instance (`api.ts`: token refresh, CSRF header), via a service module beside the code that uses it, which declares its body types as aliases of the generated `api/schemas.ts` (never edited by hand) and checks each request body with `satisfies`.
- Server data is loaded with TanStack Query and changes patch the cache with `setQueryData`, never kept in an effect's or a component's own state: the cache is what `AuthProvider` empties when the account changes, so a user's data kept anywhere else would outlive the session.
- The query client never retries or refetches on focus or reconnect by default (docs/decisions/frontend.md).
- Read a failed request's status and code with `errorResponse` and `errorCode` (`errors.ts`).

## Components

- Form fields go through `components/forms/`: `FormField` for an `<input>`, `TextAreaField` for text of several lines, `SelectField` for one choice from a list, all three with `useFormFields` (lint refuses a raw `<input>`, `<textarea>` or `<select>` elsewhere).
- Ask with a dialog (`components/dialogs/`, on the native modal `<dialog>`) before anything that cannot be undone: `ConfirmDialog` for a yes/no question, `FormDialog` when the answer needs a field (a password), red only with `danger`.
- `utils/download.ts` saves data already fetched as a file, since a request that needs the access token cannot be a plain link. A feature keeps its own validators.

## Phone and desktop

Every change to what a page shows is designed for both a phone and a desktop, even when the request names neither or only one. Before calling it done, look at the changed page at both of `/run-app`'s widths, and report how each looks; if the app cannot run here, say the look is unchecked. `expectReflow` proves only that nothing scrolls sideways at 320px, not that a layout reads well on a phone or fills a desktop.

## Styles

- `styles/tokens.css` holds the app's only colors: `stylesheets.test.ts` fails on a color written anywhere else, an unused token or an undefined one. Every pairing meets WCAG AA contrast; add a row to `tokens.test.ts` for a new pairing.
- Layouts adapt by wrapping (`flex-wrap`, `clamp()`, `overflow-wrap: anywhere` for long addresses), so no stylesheet has a width media query.
- Nothing moves unless the user allows motion: a transition or animation sits inside `@media (prefers-reduced-motion: no-preference)`. `stylesheets.test.ts` fails on a breach of either rule.
