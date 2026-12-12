# `frontend/src/auth/`

Everything auth, kept by every app.

- `storage.ts` holds the one copy of the session and is the only app code lint lets touch `localStorage` (its comment explains the accepted XSS trade-off).
- A session the api client refuses ends with `endSession`, which makes the login page say "Your session has ended"; a logout (`clearAuth`) never does. Every logout goes through `useLogout`.
- `AuthProvider` reads storage with `useSyncExternalStore`, so a session ended by the api client or another tab re-renders the app at once. It owns the TanStack Query cache and empties it whenever the signed-in email changes, so every way a session ends or changes account clears it before the next render; `updateEmail` (an email change on this account) is the one change that keeps it.
- `useAuth` lives apart from `AuthProvider` so fast refresh keeps working.
- The emailed links' pages share `emailLink.ts` (`useEmailLink` reads the fragment's token once, strips it, and decodes the address its payload names; `linkProblemOf` reads the refusals every link page shares), `EmailLinkRequest.tsx` and `LinkProblem.tsx`.
