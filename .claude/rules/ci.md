---
paths:
  - ".github/**"
  - "ci-local.sh"
  - "deploy.sh"
---

# CI

- **Triggers:** `ci.yml` and `integration-e2e.yml` run on every pull request to `main` and on demand, never on a push to `main`, which the pull request's run already tested (docs/decisions/tooling-and-dependencies.md); `integration-e2e.yml` also runs weekly, to catch drift in base images.
- **`./ci-local.sh` runs every job of both on this machine**, on the working tree as it is (`--quick` skips the Docker stacks, `--smoke` adds both smoke jobs), so a change is checked before it is pushed. Since nothing runs after a merge, a pull request behind `main` gets `main` merged into it and passes `./ci-local.sh` before it is merged.
- **The batch**, in a repository with a `next` branch (a private app; `CLAUDE.md`, "Pull requests"). Work merges into `next`, where no workflow runs; about every 3 pull requests `next` goes to `main`:
  1. Merge `main` into `next` if it is behind (a security fix may have gone straight there).
  2. In the main checkout, on `next`: `./ci-local.sh`, with `--smoke` when a file the Deploy smoke job looks for changed.
  3. Open one pull request from `next` to `main`. Its description lists the pull requests in it and repeats each `Closes #N`.
  4. Merge nothing into `next` while it is open: each push reruns every job. Fix a failure locally, pass the failed checks there, and push once.
  5. Merge it with a merge commit, never a squash, and don't delete `next`. Then bring `next` level: `git fetch origin && git push origin origin/main:next`.
- **Deploy smoke** takes about 9 of a full run's 27 billed minutes, so on a pull request its steps run only when a file listed in its "Look for deployment changes" step changed; weekly and on demand they always run. Add a file there when `smoke_deploy.py` or `deploy.sh` starts to depend on it.
- **Dependabot auto-merge** (`dependabot-auto-merge.yml`) is the one workflow with a write token, so it never checks out code. It lists the ecosystems and compose images that may merge by themselves: a new one waits for a person until it is added there. Its job is not a required check, so it is not in README's list.
- Every other job has a read-only token, every job a timeout, and actions are pinned to commit SHAs (zizmor checks the workflows).
- README lists the status checks to require on `main`; `check_required_checks.py` fails when it differs from the workflows' job names, so add a new job to that sentence.
- `check_versions.py` fails when the Python or Node version differs between the Dockerfiles, `lock_deps.sh` and the workflows' setup steps: Dependabot bumps neither, so change them together by hand.
- `check_build_pull.py` fails on a production build without `--pull` in README, any `CLAUDE.md`, `.claude/rules/` or `docs/`.
- `check_skill_frontmatter.py` fails on a `SKILL.md` header YAML would misread (a plain value holding `: ` or ` #` needs quotes): such a skill loads with every field dropped.
- `check_decision_refs.py` fails on a citation of `docs/decisions/` that names a file that doesn't exist (after a rename or merge of an area file).
- `check_claude_files.py` fails on a `paths:` glob in `.claude/rules/` that matches no tracked file (the rule would never load), and on a file Claude loads on demand (a path-scoped rule, a nested `CLAUDE.md`, a `SKILL.md`) over 30 KiB: split it or move detail into a file it points at. Its planted cases run first, every run.
- `check_claude_hooks.sh` fails when a hook in `.claude/hooks/` stops asking, fixing, reporting or blocking on its planted cases (the guard and backend cases in Backend unit, the frontend ones in Frontend unit): add a case with a new hook or pattern.
- CI also fails on trailing whitespace outside `*.md` and on a file without a final newline (`.editorconfig`).
