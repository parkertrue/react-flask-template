---
name: audit
description: Run a tier of the /audit-* checks (daily, periodic, ops, release) as parallel subagents and merge their reports into one prioritized summary with a READY or BLOCKED verdict.
argument-hint: "<daily|periodic|ops|release> [check ...]"
disable-model-invocation: true
---

# /audit

Runs several audit checks and merges their results. Each check is defined in
`.claude/skills/<check>/SKILL.md` and follows
`.claude/skills/_audit-shared/RULES.md`. The user invoking `/audit` is their
explicit request to run every check in the chosen tier, so launch them as
described below.

## The checks

| Command | Covers | When to run |
|---|---|---|
| `/audit-infra [layer]` | Config and infrastructure at every layer, bottlenecks | Daily, or after any config or infra change |
| `/audit-tests` | Test infrastructure and patterns, then coverage gaps; mutation spot checks | After a feature lands |
| `/audit-security` | ASVS L2 code review, dependency CVEs, scans of the local test stack | After auth, config or dependency changes |
| `/audit-recovery` | Failure drills on a throwaway production-config stack; restore and compromise readiness | After infra changes |
| `/audit-code` | Comments, dead code, debug leftovers, naming consistency; imports a built-in or a common library could replace; the lint setup itself | Before a PR |
| `/audit-a11y` | WCAG 2.2 AA beyond what axe catches | After UI changes |
| `/audit-legal` | Licenses (the template's and its dependencies'), privacy law, terms, user content, accessibility law, required notices; risks for a lawyer, not legal advice | Before publishing, and after a change that collects new personal data or adds a third-party service or dependency |
| `/audit-docs` | README, `docs/` and CLAUDE.md against the code | After significant changes |
| `/audit-scaffold` | Acts out "Starting a New App" in a throwaway worktree | After structural changes |
| `/audit <tier>` | Runs a tier (`daily`, `periodic`, `ops`, `release`) and merges the reports | `release` before publishing |

Shared material lives in `.claude/skills/_audit-shared/`: `RULES.md` (what every check follows: CLAUDE.md is the spec, read-only boundaries, severity, report format), `SOURCES.md` (the outside standards each layer is measured against), and the open work is the repository's GitHub issues, plus `docs/deployment.md`'s "Before Going Live" checklist for what every deployment does before real users arrive. Accepted trade-offs, so audits stop re-reporting them, are in `docs/decisions/`, one file per area (its `README.md` lists them).

## Tiers

| Tier | Checks | When |
|---|---|---|
| `daily` | audit-infra | Every day, or after any config or infra change |
| `periodic` | audit-tests, audit-security, audit-code, audit-a11y, audit-docs, audit-scaffold | Every week or two, and after any feature lands |
| `ops` | audit-security, audit-recovery | Monthly, and after infra or deployment changes |
| `release` | every check above, plus audit-legal | Before tagging a release or publishing the template |

`audit-legal` runs only in `release`, or on its own (`/audit-legal`) after a
change that collects new personal data, adds a third-party service, or adds
a dependency.

**Arguments:** `$ARGUMENTS`. The first word is the tier. Any further words
name individual checks to run instead of the tier's list (for example
`/audit periodic audit-code audit-docs`). With no arguments, show the table
above and ask which tier to run. Do not guess.

## Running

1. Record the commit (`git rev-parse --short HEAD`, branch, and whether the
   tree is clean). If Docker is not running (`docker info`), tell the user that
   the Docker-dependent parts will be reported as skipped, and continue.
2. Split the tier's checks into two groups:
   - **No Docker:** audit-code, audit-docs, audit-legal.
   - **Docker** (they share the test or production-config stack, which only
     one may use at a time): audit-infra, audit-tests, audit-security,
     audit-a11y, audit-scaffold, audit-recovery, in that order.
3. Launch every check in the no-Docker group at once, plus the **first**
   check of the Docker group, each as a background `general-purpose` subagent.
   When a Docker check finishes, launch the next one. Never run two Docker
   checks at once. Prompt each subagent with:

   > You are running the `<check>` audit check, which the user started through
   > `/audit <tier>`. Read `.claude/skills/<check>/SKILL.md` and carry it out
   > exactly, with an empty scope (cover everything), following
   > `.claude/skills/_audit-shared/RULES.md`. <For the no-Docker group, add:
   > "Start no containers in this run; other checks are using Docker. Read-only
   > Docker commands are fine (RULES.md). List any step that needs a running
   > stack under Unverified / Skipped.">
   > Write your report to `temp/audits/` as RULES.md says, and reply with only
   > the summary RULES.md asks for.

4. While they run, tell the user what is running and what is queued. Do not
   predict results.

- **Known recipe problems:** if a Docker check's recipe is known to trip
  (something a recent run hit and RULES.md does not yet cover), say so in
  that check's prompt.
- **A check cut off** (the host suspends, an API session limit): resume that
  same subagent with `SendMessage` instead of starting it over; the results
  it recorded survive.
- **One check on its own:** the `/audit-*` skills are
  `disable-model-invocation`, so only the user can type them. When the user
  asks Claude to run one, launch a `general-purpose` subagent with the
  prompt above (scope as the user gave it) and tell it to follow that
  check's `SKILL.md` exactly.
- **The Docker checks stay one at a time:** a lock letting two share the
  stack was measured and declined (it would save under half an hour of a
  release run).

## Reading reports

The reports in `temp/audits/` (gitignored) hold the evidence and the exact
suggested fixes: read the report before acting on one of its findings, and
name the report IDs in the issue or PR that acts on them. Each run numbers
its findings afresh, so the same ID in an older report is a different
finding; `LEGAL-*` and `DOCS-*` keep counting up across reports. An `F-*`
ID is one found during other work, not by an audit.

## Consolidating

When every check has finished, read each check's report file (not just the
summary it returned) and write `temp/audits/YYYY-MM-DD-audit-<tier>.md`:

```markdown
# Audit (<tier>) — YYYY-MM-DD

Commit: <sha> (<branch>), clean|dirty
Verdict: READY | BLOCKED — N blockers
Checks: <check>: <verdict> (<report file>), ...

## Blockers
## High
## Medium
## Low and nits
(one line each: ID, location, finding, fix; link the check's report)

## Excluded
What the checks saw that an issue, the checklist or `docs/decisions/` already documents:
one line each, the check, the issue or entry, and any edit proposed to it.

## Cross-check themes
Problems reported by more than one check, merged into one item, and patterns
(for example, several findings with the same root cause).

## Proposed PRs
One plan across every check, rebuilt from the checks' own plans by
RULES.md's rules (Report, *Proposed PRs*): a problem several checks report
is one item in one PR, and every finding not going to an issue or
`docs/decisions/` is in exactly one PR, lows and nits included. Each PR lists
the IDs it fixes, its changes, its guards (the Prevent column,
deduplicated) and its tests.

## Decisions for you
Collected from every check and merged where they are the same choice, in
RULES.md's form, plus any the cross-check grouping raises. "None." if
there are none.

## Recording plan
One table for every ID in every check's report, in RULES.md's form; check
the total matches the summed counts.

## Proposed issues
Collected from every check and merged where two propose the same issue,
in RULES.md's form.

## Proposed decision entries
Collected from every check, for the user to accept or reject, each under
the `docs/decisions/` file it goes in.

## Skipped
What no check could cover in this run, and why.

## Timings
| Check | Start | First container | Last teardown | End | Minutes using Docker | Minutes in all |
|---|---|---|---|---|---|---|
(one row per check, from its report's Timings line; for a no-Docker check,
leave the container columns empty)
```

The verdict is BLOCKED if any check found a blocker, or any check could not
run at all.

Then reply to the user in RULES.md's reply form, across every check: the
verdict and the accounting (findings by severity, per check, and every
excluded item with its issue or entry, so nothing is silently dropped);
then the findings grouped by proposed PR, each on its own line with its own
ID, each PR's decisions in full beside it; then the issue and
`docs/decisions/` groups the same way; then the path to the consolidated report.
Check by script that every ID in every check's report appears in the reply
exactly once. A known blocker still blocks. Do not fix or record anything.
End by asking the user to answer the decisions, one at a time, and whether
to record every finding as the *Recording plan* says (combined with what
the open issues and `docs/decisions/` already hold): opening or commenting
on each issue, and adding each entry, once the user approves it.
