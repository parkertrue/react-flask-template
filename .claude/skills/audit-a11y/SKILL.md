---
name: audit-a11y
description: Accessibility audit against WCAG 2.2 AA and CLAUDE.md's accessibility rules, covering what axe cannot - keyboard flow, focus management, announcements, error handling, reflow, target size and contrast in every state.
disable-model-invocation: true
context: fork
---

# /audit-a11y

First read `.claude/skills/_audit-shared/RULES.md` and follow it throughout.
Then read `.claude/rules/accessibility.md` (the spec), plus `SOURCES.md` (React / frontend, Accessibility) from the same
folder as RULES.md, and `docs/decisions/` (its README and `frontend.md`). This check runs Docker: record all four
Timings (RULES.md, Report).

axe already runs on every shared page in `frontend/e2e/accessibility.spec.ts`,
and each feature's spec runs it on its own pages, but axe covers only about a
third of WCAG. This check covers the rest.

## 1. Read the code

Read every page, layout and form component in `frontend/src/` (`pages/`,
`components/`, `features/*/`), plus `styles/tokens.css` and the shared styles.

- Every page: one `h1`, a `<PageTitle>`, a sensible heading order, landmarks
  (`header`, `nav`, `main`), and a skip link or equivalent.
- Forms: every field through `FormField`, `TextAreaField` or `SelectField`
  (label, hint and message tied by
  `aria-describedby`, `autoComplete` set; lint refuses a form without
  `noValidate`), focus on the first
  invalid field after a failed submit, errors announced (`role="alert"`),
  success announced (`role="status"`), `aria-invalid` on invalid fields.
- Busy states: `aria-disabled` or `readOnly` rather than `disabled`, with
  handlers guarded; the busy state visible (and its label still legible).
- Navigation: focus moves to the new page's `h1` on route change (CLAUDE.md's design);
  back and forward work.
- Dynamic content: "Load more" moves or keeps focus sensibly and announces new
  items; the API status demo announces changes without being noisy; a step
  that changes without a navigation (sign-up's "Check your inbox", a
  refused link's message) moves focus to its own heading or message.
- Contrast: `styles/__tests__/tokens.test.ts` computes every ratio (4.5:1
  text, 3:1 large text and UI components, including focus rings, borders of
  inputs, and disabled-looking states). Check that it lists every pairing the
  CSS actually uses. Motion needs no check: `stylesheets.test.ts` refuses a
  transition or animation outside `prefers-reduced-motion: no-preference`.
- Also: `lang` on `<html>`; forced-colors mode (Windows High Contrast) keeps
  focus rings, borders and states visible; `autoComplete` on every field
  where a purpose applies; input limits (such as the notes example's length) tell the
  user rather than silently stop typing.

## 2. Check it in a browser

Bring up the E2E stack (follow the Docker rules in RULES.md) and drive it
with Playwright from a script in the scratch directory. Setup that works:

- Import from `<repo>/frontend/node_modules/@playwright/test` (there is no
  top-level `playwright` package); axe from `@axe-core/playwright` in the same
  folder.
- Launch Chromium with `args: ['--host-resolver-rules=MAP localhost 127.0.0.1']`
  and `ignoreHTTPSErrors: true`, against `https://localhost:8443`.
- Reach busy states by delaying API responses with `page.route(...)`; force
  the page-level error page by returning malformed data from a feature's list API (`/api/notes` in
  the template) (a
  layout-level crash can't be forced in a production build: review that one
  in code); reach the expired-session state with `expireAccessToken` from
  `frontend/e2e/helpers.ts`, or by corrupting `access_token` in
  localStorage and clearing cookies.
- **Sign-up:** sign up as `e2e/helpers.ts`' `register` does, reading the
  link from Mailpit's API (`127.0.0.1:8026`, `emailedLink`). Check the
  "Check your inbox" step (focus on its h1; Send again busy, sent and
  failed; "Use a different email" focusing the Sign up h1), and the link's
  page (`/signup/complete`): its field errors, `PASSWORD_GUESSABLE` and
  `PASSWORD_BREACHED` on the Password field, the read-only address, and a
  missing, expired, forged, used and already-registered link (answer the
  codes with `page.route`), each focusing its message and its lone link 24
  px tall. Read both sign-up emails (`auth/emails.py`) for usable wording:
  the link on its own line, what it is for, how long it lasts, what to do
  if unasked, each paragraph one line.
- **The other emailed links:** the password reset (`requestReset`,
  `fillReset`), the email change and its undo (`askToChangeEmail`; the undo
  link from the old address's email): each page's click before it posts,
  and its problem states (missing, expired, forged, used; the
  `UNSIGNED_*_LINK` constants in `e2e/helpers.ts`), each focusing its
  message; the undo page's link on to the password reset.
- After navigation (including back and forward), wait for the focus change
  before reading `document.activeElement`; read straight after `waitForURL`
  and it is too early.

Check on every page, logged out and logged in:

- **Keyboard only:** Tab through everything. Order matches the visual order,
  focus is always visible and never hidden behind anything (2.4.11), nothing
  traps focus, every control works with Enter or Space.
- **Reflow and zoom:** at 320 CSS px width (1.4.10) and with text-only zoom
  at 200% (set the root font size to 200%; 1.4.4), no horizontal scrolling
  and no clipped content. Text spacing overrides (1.4.12) don't break layout.
  Sign in and link with a long address that has nothing to break at, as
  `e2e/helpers.ts`' `uniqueEmail` and `LINK_ADDRESS` are: a short one hides
  an overflow.
- **Target size:** interactive targets at least 24×24 CSS px or spaced
  (2.5.8). Measure with `getBoundingClientRect`.
- **States:** read `accessibility.spec.ts` and each feature's spec first:
  they run axe on most states (form errors, busy and failed actions, a
  failed load, the error page, a session that ended, edit mode, the open
  delete dialog). Run axe (`@axe-core/playwright`, as they do) on any state
  they miss. Check every dialog (`ConfirmDialog` deleting a feature's item, such as a note, and
  logging out all devices, `FormDialog` deleting the account, changing the
  email and changing the password): its initial
  focus, the focus returned after Cancel, the focus after confirming (for
  logging out all devices, the busy button, then the home page; for the
  account, the login page's `h1`, with the message that the account is
  gone), and, for
  `FormDialog`, a failed submit's message inside the dialog. `SessionsList`:
  after "Log out" on a device, focus moves to the next device's button or
  "Log out all devices".
- **Accessibility tree:** take `page.locator('body').ariaSnapshot()` for
  each page and check names, roles and states read sensibly.

Anything only a real screen reader can settle (how an announcement actually
sounds) goes under *Unverified* as a manual item.

Tear the stack down when done.

## 3. Test coverage of the rules

Which of the rules above are pinned by tests (unit tests asserting focus and
roles; E2E)? Report all untested rules as **one** medium finding listing
each rule and its proposed test, since the next change can silently break
any of them.

## Out of scope
Visual design taste. Anything WCAG AAA.

Write the report as RULES.md describes, with ID prefix `A11Y`. Give the WCAG
success criterion number for each finding. A real usability problem that no
AA criterion covers is reported as "no SC (usability)", rated low, rather
than stretched to fit a criterion.
