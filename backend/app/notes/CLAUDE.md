# `backend/app/notes/`

- **`notes/`** — the example CRUD feature, which follows every rule in `.claude/rules/feature-backend.md`: `GET /api/notes` cursor-paginated, newest first (`get_notes`), `POST` capped at `NOTES_MAX_PER_USER` (1000), and `PUT`/`DELETE /api/notes/<id>` through `get_own_note_or_404`.
