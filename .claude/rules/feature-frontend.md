---
paths:
  - "frontend/src/features/**"
---

# Building a Feature: frontend

The backend's part, the tests and the docs are in `.claude/rules/feature-backend.md`.

Each rule holds on its own; notes, the example, follows all of them (in parentheses).

- A service module for its requests, each body checked against its generated type with `satisfies`, and a TanStack Query hook for its data (`useInfiniteQuery` for a paginated list, exposing `loadMore`/`hasMore`), which patches each change into the cache with `setQueryData`. (`notesService.ts`, `useNotes`.)
- Its own validators, mirroring the backend's limits and tested with `backendConstant`, not a copied number; its fields through `FormField`, `TextAreaField` or `SelectField`; an outcome shown only visually announced on one persistent `role="status"` line; anything that cannot be undone asked first with `ConfirmDialog`. (`validation.ts`, `NotesPage`, `NoteItem`.)
