# `frontend/src/pages/`

The pages every app keeps: home, login, sign-up and password reset (two steps each), the email change's two link pages, the account page, not-found, error, and the legal placeholders (each opens with `PlaceholderNotice`). Account settings belong on `AccountPage`.

## Emailed-link pages

- The link reads its token from the fragment once and strips it from the address bar and history (`useEmailLink`). The address shown comes from the token's payload, never anything else the link carries, in full (a field cuts a long address off) and also as a read-only `username` for password managers.
- The email change's two pages are under no guard and ask for a click before they post, since some mail scanners open links. `CompletePasswordResetPage` is under no guard too, so a signed-in user's link is not lost to `GuestRoute`'s redirect; on success it logs this browser out, since the backend ended the session.
- A missing, expired, forged or used link replaces the form with what to do next, focused.
- Sign-up's terms and privacy links open in a new tab, so the form keeps its values. The password rule is the field's hint from the start, and a guessable or breached password is the field's own message, focused.

## Account page

- It refetches the account on window focus and shows the address it answers, the navbar's too, so an email change completed elsewhere shows at once; the device list refetches on focus as well.
- Ending one other device's session does not ask first, since logging in again undoes it; logging out all devices asks in a `ConfirmDialog`; deleting the account asks for the password in a `FormDialog`, typing it being the confirmation.
- After a control goes away (a device logged out), focus moves to the next one.
