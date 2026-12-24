# E2E tests

- Playwright against the full stack: `docker-compose.test.yml` with the `e2e` profile, never the production compose file. It ignores the self-signed certificate.
- Each test registers its own account (`registerAndLogin`, through the emailed link, so every run goes through the queue, the worker, SMTP and the link's page), so tests never share state and a retry starts clean.
- Shared steps and checks live in `e2e/helpers.ts`: read it before writing a step. The checks (`expectNoViolations`, `expectNoCspViolations`, `expectReflow`, `expectVisibleFocus`, `expectTargetSize`) are what every page's spec runs, and lint counts any `expect*` helper as an assertion. Test emails are long with nothing to break at, so every reflow check sees a realistic address. A feature's own steps live in its spec.
- `accessibility.spec.ts` covers every shared page and its busy and failed states; each feature's spec covers its own.
- `helpers.spec.ts` checks what the checks do on what no page here holds: `expectVisibleFocus` on an `<iframe>`, which is one Tab stop, outlined if the element focused inside it is.
- `nginx.spec.ts` checks nginx's promises over the wire, including a stopped and a replaced backend.

## Pitfalls

- **Injecting CSS:** nginx's CSP refuses a `<style>` element (and `expectNoCspViolations` fails the test). Use a constructed `CSSStyleSheet` on `document.adoptedStyleSheets`, as `expectReflow` does.
- **`getByText` matches a text field's own value:** wait for a list item, not the text.
- **Playwright's browser:** after a Playwright bump, E2E fails at once with "Executable doesn't exist ... chromium_headless_shell-NNNN". Run `npx playwright install chromium` in `frontend/`.
