---
paths:
  - "backend/app/*/models.py"
  - "backend/app/*/schemas.py"
  - "backend/app/*/routes.py"
  - "backend/app/features.py"
  - "backend/migrations/versions/*.py"
---

## Building a Feature

What every feature that keeps a user's rows needs, renamed from notes or built from scratch. Each rule holds on its own; notes, the example, follows all of them, so while it exists its code shows each one (in parentheses). Where a feature plugs in is README's "Where a feature plugs in", its jobs included.

**Backend** (`backend/app/<feature>/`)
- **Its table** references `users.id` with `ondelete='CASCADE'` (`test_foreign_keys.py`), is registered for the data export with `register_export` from the feature's blueprint (`test_exports.py`), and sizes each column with a named constant beside it that the schemas import; `backend/CLAUDE.md`'s "Models and schemas" says why. Its migration is generated as README's step 4 says.
- **A list that grows** is cursor-paginated, newest first, on an index of its owner and id (`db.Index('ix_<table>_user_id_id', 'user_id', 'id')`): the request takes `?before=<next_cursor>&limit=`, the query keeps the user's rows with `id < before`, orders by id descending and reads `limit + 1` rows, and only when that extra row comes back is `next_cursor` the page's last id. Unlike an offset, a cursor neither skips nor repeats rows added between pages, and every page costs the same. A table with one row per user needs neither: a unique `user_id` is its index and its cap. (`get_notes`, `Note`'s index.)
- **One owned row by id** (`PUT`/`DELETE /api/<feature>/<id>`) is read with the owner in the query, so another user's row is a 404 exactly like a missing one and probing ids reveals nothing; an id above `ID_MAX` (`utils/ids.py`) is a 404 before the query, since the converter's `max=` would make it a 405 on a path two rules share. (`get_own_note_or_404`.)
- **A per-user cap**, a constant beside the model: a create counts the user's rows on the owner index and, once the cap is reached, answers 409 `QUOTA_EXCEEDED` through `quota_exceeded` (`utils/errors.py`). nginx's per-IP rate bounds requests, not storage, and the caps are what keep the data export bounded. (`NOTES_MAX_PER_USER`.)
- **Its bodies** are response models, regenerated for the frontend after every change (`export_schemas.py`, then `npm run api-types`; both drift tests fail until then); its free text passes `is_plain_text`; every error code it sends is in the frontend's `ERROR_CODES` (`src/test/__tests__/fixtures.test.ts` compares them).

**Tests and docs**
- Backend unit tests in `tests/unit/<feature>/` (its own fixtures in that folder's `conftest.py`), another user's row among them; integration tests in `tests/integration/<feature>/` only for what needs real MySQL or Redis. Frontend tests in the feature's `__tests__/`, its fixtures in `__tests__/fixtures.ts`. Each package and folder needs 95% coverage on its own. (`tests/unit/notes/`, `other_user_note`.)
- An E2E spec for its journeys, with `expectNoViolations` on each of its pages and their busy and failed states, `expectReflow`, `expectVisibleFocus` and `expectTargetSize`. (`notes-crud.spec.ts`.)
- A row in `docs/personal-data.md`'s table for what it keeps about people.

The frontend's part is in `.claude/rules/feature-frontend.md`.
