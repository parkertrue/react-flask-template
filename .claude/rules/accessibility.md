---
paths:
  - "frontend/src/**/*.{tsx,css}"
  - "frontend/e2e/**"
---

# Accessibility (WCAG 2.2 AA)

A requirement, not a polish step.

- **Pages:** every page renders a `<PageTitle>` and one `h1`. `Layout` moves focus to the new page's `h1` on navigation (a screen reader reads it, naming the page), or to `<main>` on a page without one.
- **Forms:** fields go through `FormField`, `TextAreaField` or `SelectField` (label, hint and message tied to the input with `aria-describedby`, `autoComplete` set; lint refuses a raw control elsewhere), and a live limit such as a character counter is its hint. Forms are `noValidate`, so the app's own messages show, and a failed submit focuses the first invalid field.
- **Messages:** what appears after an action uses `role="alert"` (errors) or `role="status"`. An outcome shown only visually (a note added, saved or deleted) is announced on one persistent, `.visually-hidden` `role="status"` line, as `NotesPage` does: a live region must be in the page before its text changes.
- **Focus:** when a control that has focus goes away (the last "Load more"), move focus to what replaced it.
- **Busy states:** mark controls `aria-disabled` or `readOnly`, never `disabled`, which drops keyboard focus, and guard the handler instead. A checkbox or a select ignores `readOnly`: mark it `aria-readonly` and guard its change handler, as `CompleteRegistrationPage` does for its checkbox. A read-only field gets the muted background (`forms.css`), so it doesn't look editable; a busy button has one inactive look whatever its color, still 4.5:1 (`buttons.css`), and its label ("Saving...") says what it is doing.
- **Targets:** a link outside a sentence (a list of links, or one alone in its paragraph) needs padding to reach 24px: give it `.padded-link` (`base.css`). `expectTargetSize` exempts a link only when its paragraph, address or label holds other text.
- **Colors** come from `tokens.css`.
- **Checks:** `e2e/accessibility.spec.ts` runs axe on every shared page and its busy and failed states (both shared dialogs included), plus one `h1` and heading order, and checks each page's reflow at 320px, text spacing and 200% text, visible focus on every Tab stop, 24px targets, and focus after back and forward. Each feature's spec does the same for its own pages.
