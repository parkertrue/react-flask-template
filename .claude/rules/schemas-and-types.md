---
paths:
  - "backend/app/**/schemas.py"
  - "backend/export_schemas.py"
  - "frontend/src/api/**"
---

# Schemas and the frontend's types

Every JSON body a route returns is built through a response model (`TokensResponse`, `MessageResponse` in `utils/schemas.py`, `SessionsResponse`, ...), never a dict: `export_schemas.py` writes the JSON Schema of every model in a `schemas.py` to `frontend/src/api/schemas.json`, and the frontend's `npm run api-types` turns that into the types its services use. After changing a schema run both; `tests/unit/test_export_schemas.py` and the frontend's `apiTypes.test.ts` fail while either file is stale. A model named `...Request` or `...Query` is written as the client sends it, any other as the client gets it.

Timestamps are UTC: the MySQL connection's time zone is pinned to it, and since DATETIME comes back naive, a response schema declares each one as `UtcDatetime` (`utils/schemas.py`), which states the zone when serializing, or browsers read it as local time; `tests/unit/utils/test_schemas.py` fails on a bare `datetime` in any schema.

Every free-text field (passwords have their own rule, in `backend/app/auth/CLAUDE.md`) must pass `utils/text.py`'s `is_plain_text`: letters, marks, numbers, punctuation, math/currency/modifier symbols and spaces, inside the Basic Multilingual Plane, so no emoji, no © or °, and no control or zero-width characters. Staying in the BMP makes every character one UTF-16 unit, so the frontend counts with plain `.length` and the native `maxLength`; apply the same check to any new text field.
