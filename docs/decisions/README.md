# Decisions

Choices an audit would otherwise flag, recorded so every run stops re-raising
them. Each entry says what was chosen and why. A check reports an entry here
only if its **Revisit when** condition has come true, or the code no longer
matches the entry (then the entry is stale and that is the finding).

Add an entry when a finding is deliberately kept as-is, in the file it
fits. Delete one when the code changes so it no longer applies. Open work
belongs in `.claude/skills/_audit-shared/OPEN-ISSUES.md`, not here.

In a *Revisit when*, "a deployment", "a real server" and "production" mean
one that serves real users and holds their data. A server the maintainer runs
for testing doesn't count, even one that deploys every merge to `main`.

## The files

| File | Holds |
|---|---|
| `auth-and-accounts.md` | passwords, tokens and sessions, sign-up, emailed links, the data export |
| `rate-limits.md` | Flask's and nginx's limits, and what happens to them without Redis |
| `outages-and-failures.md` | Redis outages, the health check, writes the client was told failed |
| `data-stores.md` | MySQL, external services, TLS and encryption at rest, production data |
| `deploy-and-infrastructure.md` | containers, deploys, images, the edge, Docker Bench, logs, email, jobs |
| `frontend.md` | data loading, caching, dialogs, user text, CORS |
| `tooling-and-dependencies.md` | library choices, lint, mutation checks, CI triggers |
| `licensing.md` | the template's license, the images', Redis's, the legal placeholders |

## An entry

A paragraph that starts with its title in bold, then who decided and when if
the user did, then what was chosen and why, and what it costs:

```
**The choice, in a few words** (user, YYYY-MM-DD). What was
chosen, why, and the risk accepted. *Revisit when:* the condition that would
make the choice wrong.
```

Every entry ends with a *Revisit when*: the concrete change (to the code, the
load, the deployment) that would reopen it. Code and docs cite an entry by its
file, as `(docs/decisions/rate-limits.md)`, and name the entry where the file
holds several that could fit (`.github/scripts/check_decision_refs.py` checks
that every cited file exists).

## How audits use it

Every audit reads the files in its scope before it reports (`RULES.md`,
"Sources of truth", in `.claude/skills/_audit-shared/`). A finding an entry
already covers is listed as excluded, not reported. Audits never edit these
files: a report's *Recording plan* proposes new entries, naming the file each
goes in, and edits to existing ones, which the main conversation applies once
the user approves.
