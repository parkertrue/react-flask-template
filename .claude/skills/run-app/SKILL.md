---
name: run-app
description: Launch this app's dev stack and drive it in a real browser to see a change working - sign up a throwaway account through the emailed link, visit the pages at desktop and phone widths (light and, if it has one, dark), screenshot them, then delete the account and stop what was started. Use to run, start or screenshot the app, or to check a UI change in the real app rather than only in tests.
argument-hint: "[pages or flow to check]"
---

# Running the app and looking at it

E2E (`npm run test:e2e`) proves behavior; this is for seeing it: a change's look at two widths (and both color schemes, where the app has a dark theme), or a flow tried by hand. With an argument, visit those pages or try that flow; without one, the full tour below.

## 1. Start what is not running

The dev stack is MySQL, Redis and Mailpit in Docker; the backend, worker and Vite run on the host (`.claude/rules/core.md`, "Development Workflow").
- **Docker services:** if `docker ps` shows no `app_dev` containers, start them, always from the **main checkout's** directory, even when the session works in a worktree (`.claude/rules/docker-stacks.md`): `docker compose --env-file .env.dev -f docker-compose.dev.yml up -d --wait`. Compose may recreate stopped containers; the data survives in the volumes. Never start a second set from a worktree.
- **Backend and worker:** if `http://localhost:5000/api/health` does not answer, check port 5000 is free and run `./run_dev.sh` from `backend/` in the background.
- **Frontend:** if `http://localhost:5173` does not answer, check port 5173 is free and run `npm run dev` from `frontend/` in the background.
- If a port is taken by something else (another app or checkout), say so and stop: don't kill what this session did not start unless the user says to.

Note what this session started, to stop exactly that at the end.

## 2. Drive it with a throwaway Playwright script

Write the script in the session's scratch directory, outside the repository, and load Playwright from the app's own install by absolute path (`require('<repo>/frontend/node_modules/@playwright/test')`, its `chromium` and `expect`; `expect` works outside the test runner too), so nothing is installed and nothing lands in the repository. Take selectors from `frontend/e2e/helpers.ts` (`requestLink`, `fillRegistration`, `login`, `openAccount`) and the specs, which track the pages' labels; don't guess them.

Widths 1280 x 800 and 375 x 812, a browser context for each width and scheme. The schemes are `light` and, only if the app's CSS has a dark theme (`grep -rn prefers-color-scheme frontend/src`), `dark`; without one, take light only and say the app has no dark theme.

The tour:
1. **Sign up** a throwaway account, `run-app-<timestamp>@example.com`, with a password of 15 or more characters: request the link on `/signup`, read it from Mailpit (`http://127.0.0.1:8025/api/v1/search?query=to:"<address>"`, then `/api/v1/message/<ID>`, its `Text`; the dev link is `http://localhost:5173/signup/complete#token=...`), and finish registration. Sign up once, in the first context, and log in in the others (each login adds a session to `/account`'s list, which is expected).
2. **Visit and screenshot**, named `<shot>-<width>-<scheme>.png`:
   - `home`: the home page, full page.
   - `notes` (while the example exists; else the app's own feature page): add two notes, open one's edit, then a full-page shot with the edit open.
   - `account`: `/account`, full page.
   - `account-delete-dialog`: open the account-deletion dialog, take a viewport shot (a full-page shot misdraws a modal's backdrop), then cancel.
3. **Delete the account** from the last context, through `/account`'s deletion dialog with its password, and check that logging in again fails.

Then look at the screenshots yourself (read the image files) and report what you see against what the change meant to do: layout at each width, contrast, focus rings, anything cut off or overlapping. Show the user the ones that matter.

## 3. Stop what you started

- Stop the backend, worker and Vite tasks this session started, by their task id.
- Then list what still holds ports 5000 and 5173 with its command line, and stop those exact processes if they are this session's: stopping a task can leave Vite's `node` child and, on Windows, Flask's reloader children (`python.exe wsgi.py`) running (see the user-level machine rule, if any).
- Leave the Docker services running unless this session started them; then ask the user, or stop them (`docker compose ... stop`, from the main checkout) if they asked for a clean finish.
- Delete the scratch script; keep the screenshots until the user has seen them.
