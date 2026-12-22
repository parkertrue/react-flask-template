---
name: issue
description: Work one GitHub issue from spec to pull request in its own worktree - read it, settle its spec with the user, plan, implement, mutation-check, pass the quick checks, open the PR, and hand back the Docker checks and the merge.
argument-hint: "<issue number>"
disable-model-invocation: true
---

# /issue

Works issue `$ARGUMENTS` end to end in a worktree of its own. With no number, list the open issues (`gh issue list`) and ask which one. The root `CLAUDE.md`'s "Issues" paragraph holds the rules this follows.

## 1. Read it and settle the spec

- `gh issue view <N> --comments`. If it names audit report IDs, read those findings in the main checkout's `temp/audits/` (gitignored, so not in a worktree; the `audit` skill's "Reading reports").
- The body is the spec. Check it for each of three parts and name any that is missing or vague: **what** changes, **why**, and **done when** (the behavior or test that shows it is done). Interview the user about the gaps, one question at a time, and propose a new body. Edit the issue (`gh issue edit <N> --body-file <file in the scratch directory>`) only once they approve it.
- Decide with the user what to fix, what to record in `docs/decisions/` as a deliberate trade-off instead, and what to leave. If the answer is "record, don't fix", that is the whole change.

## 2. A worktree of its own

**The base** below is `next` if `origin` has that branch, else `main` (`CLAUDE.md`, "Pull requests").

Start from the main checkout, not from inside another worktree.
- `git fetch origin`, then make the worktree from an up-to-date base: Claude Code's own worktree support (`EnterWorktree` named `issue-<N>`) if the session has it, else `git worktree add .claude/worktrees/issue-<N> -b issue/<N>-<slug> origin/<base>`. The slug is a few words of the title.
- Claude Code names its worktree's branch itself: rename it (`git branch -m issue/<N>-<slug>`) and check its base (`git log -1 --oneline` matches `origin/<base>`; `git reset --hard origin/<base>` in the new, still empty worktree if not).
- `.worktreeinclude` copies `CLAUDE.local.md`, `.claude/settings.local.json` and `nginx/certs/` into a worktree Claude Code makes; copy them by hand into one made with `git worktree add`.
- Run `./dev-setup.sh` in it.
- Start no Docker stack from it (`.claude/rules/docker-stacks.md`).

## 3. Plan, then build

- Read the code the issue touches and the rules that load for it, then present a change-by-change plan and wait for the user's go. A change to what the plan said goes back to the user.
- Implement. New tests come with every behavior change; prove each can fail with `/mutation-check`.
- A schema change: `python export_schemas.py` from `backend/`, then `npm run api-types` from `frontend/`.
- Keep to the issue: something else found on the way becomes a proposed issue for the user to approve, not part of this change.

## 4. Check and open a draft PR

- `./ci-local.sh --quick` passes. Fix what fails; never skip a check or weaken a test to pass.
- Commit (one commit per coherent change, message in the repository's `type(scope): summary` style), push, and open the PR as a draft (`gh pr create --draft --base <base>`), since the Docker checks are still owed. Its description says what changed and why, how it was verified, and what was not, and ends with `Closes #<N>`.

## 5. The Docker checks, from the main checkout

A worktree cannot run them, and git will not check out a branch a worktree holds, so the main checkout runs them on a detached copy of the branch.

**Who runs them.** A session in a worktree made with `EnterWorktree` is refused any git command in the main checkout, so it hands back at once, without trying them first. One made with `git worktree add` may run the same steps itself, as may the user on request.

**The hand-back:** one block, in this order, for Git Bash on Windows (the README's shell for every command; PowerShell's `bash` can start WSL instead) or a terminal on macOS and Linux. Take the main checkout's path from the first line of `git worktree list`, since a terminal can open in the worktree. Add `--smoke` to `./ci-local.sh` when the change touches compose, nginx, `deploy.sh` or the Dockerfiles, or when `CLAUDE.local.md` says to.

```bash
cd <main checkout> &&
  test -z "$(git status --short)" &&
  docker compose --env-file .env.test -f docker-compose.test.yml --profile e2e down -v &&
  git checkout --detach issue/<N>-<slug> &&
  { ./ci-local.sh; git checkout -; }
docker compose --env-file .env.test -f docker-compose.test.yml --profile e2e down -v
```

The `&&` chain makes a pasted block stop at the first failure: a wrong path, or a main checkout with changes (`test -z`), runs nothing after it, and PowerShell 5.1 refuses every chained line (pasted whole or line by line). `git checkout -` runs only once the detach happened, whether `ci-local.sh` passes or fails, so a block that stopped early never moves the main checkout; the last line takes the E2E stack down either way. If the user reports that it stopped before `ci-local.sh`, ask what `git status --short` shows there: never carry or commit those changes. Once the user says the run is done, read `ci-local.sh`'s summary table from their terminal (`read_terminal`, or ask them to paste it): every job `pass`, `0 failed`. Then mark the PR ready (`gh pr ready <PR>`) and watch its CI (`gh pr checks <PR>`); into `next` none runs, and GitHub's run comes with the batch (`.claude/rules/ci.md`).

## 6. Merge, then clean up

- The merge waits for the user's approval. A PR behind its base first gets the base merged in, in the worktree, passes `--quick` there and step 5 again.
- In this order: `gh pr merge <PR> --merge`; leave and remove the worktree (`ExitWorktree`, or `git worktree remove .claude/worktrees/issue-<N>`); delete the local branch, then the remote one (`git push origin --delete issue/<N>-<slug>`). `Closes #<N>` closes the issue once it reaches `main`: on the merge, or with the batch.
- Bring the main checkout up to date (`git pull --ff-only`) and, if the developer keeps a `CLAUDE.local.md`, its State.
