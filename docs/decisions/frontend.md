# Frontend

Accepted trade-offs: what goes here, the entry format and how audits use it are in [README.md](README.md).

**Pages load data with TanStack Query hooks and submit forms from
`onSubmit`: no React Router loaders or actions, no React form actions, no
server rendering.**
- *Loaders and actions.* A loader would fire before `ProtectedRoute`
  renders, so a signed-out visit would send an unauthenticated request and
  land on the `errorElement` instead of `/login`. Using them means moving
  both guards into loaders (`throw redirect(...)`) and rebuilding the
  "Loading..." live regions on `useNavigation`; a loader would fill the same
  cache (`queryClient.ensureQueryData`), not replace it. A route `action`
  re-runs its loader, so the two come together.
- *React form actions* (`<form action>`, `useActionState`) work with these
  forms (tried on `LoginPage`, 2026-11-07), but saved three lines, split
  validation (in `onSubmit`, to focus the first invalid field) from
  submitting, and left the last error showing during a retry. Fields stay in
  state for live error clearing and a character counter.
- *Server rendering* (Next.js, React Router framework mode) would put a Node
  server where nginx serves static files, and move sign-in to cookie
  sessions. Public pages that need search indexing would take React
  Router's build-time prerendering instead.

*Revisit when:* a page needs its data before first paint, forms read
`FormData` instead of state, or a feature needs `useOptimistic`.

**TanStack Query's retries and refetches are off** (`api/queryClient.ts`).
A query is tried once: the api client already refreshes an expired token,
and a 503 or a network error shows at once rather than after three silent
tries. Nothing refetches on window focus or reconnect by default: an infinite
list refetches every page it has loaded, and would move the rows a user is
reading or editing. A page refetches when it mounts. *Revisit when:* a page
needs fresher data than a visit gives.

**Caching: nothing beyond the defaults until a feature needs it** (user,
2026-11-08).
- *Frontend.* Every query keeps a `staleTime` of 0. A longer one hides
  changes made in another tab or device. The account query alone refetches
  on window focus, since an email change usually completes in the tab its
  link opens; the account page and navbar show the address it answers
  (`updateEmail`). Prefetching spends a request whether used or not.
- *HTTP.* Every API response is `no-store`: it carries tokens and private
  data, which an ETag or `private, no-cache` would let the browser keep on
  disk after logout. A public, non-user route sets its own header, which
  `no_store`'s `setdefault` leaves alone. nginx already caches `/assets/` for
  a year and revalidates HTML.
- *Backend.* Every read is a primary-key lookup or an index page, which
  MySQL's buffer pool serves from memory. A Redis cache is for a costly read:
  its keys need their own prefix added to the `app` ACL user in every compose
  file (`check_compose.py`) and `test_redis_acl.py`, and each entry must be
  dropped when its data changes.
- Every cache holding a user's data is emptied when the session ends or
  changes account, as `AuthProvider` does for the query cache.

*Revisit when:* a feature lets data change outside the tab that shows it,
adds a public route, or adds a read costly enough to show in
`upstream_response_time`.

**`ConfirmDialog` keeps the native `<dialog>` defaults.** A click on the
backdrop does not close it, and Tab from its last button passes through the
browser's toolbar before wrapping back. Both are how `showModal()` behaves in
every browser; overriding them means hand-written focus trapping and click
handling, which `frontend/CLAUDE.md`'s prefer-the-built-in rule argues against.

**Pasted text is cut to a field's limit without a message.** A limited text
field uses the native `maxLength` (the notes example's, 256 characters), so
pasting more keeps the first 256, and the counter reading "0 characters
remaining" is the only sign. An
over-limit error instead means dropping `maxLength` and checking on submit,
for every limited field. *Revisit when:* users report losing pasted text, or
a field's limit is one people often reach.

**User text stored verbatim.** No server-side sanitizing; output escaping is
the render layer's job (React escapes text). Sanitizing on input corrupts data
and still misses other output contexts.

**No CORS.** The browser only calls a relative `/api`, same-origin in every
environment. Adding CORS would only widen what can call the API.
