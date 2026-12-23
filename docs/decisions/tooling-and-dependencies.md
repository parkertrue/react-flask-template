# Tooling and dependencies

Accepted trade-offs: what goes here, the entry format and how audits use it are in [README.md](README.md).

**CI runs on pull requests and on demand, not on a push to `main`; the drift
check weekly, not nightly** (user, 2026-12-11, as in the first app built from
the template, whose Actions minutes ran out). A pull request cost about 25
billable minutes (each job rounded up), the run on its merge as much again,
and the nightly run about 16 a day. A pull request's run already tested the
code its merge puts on `main`, as long as it was up to date, so that second
run bought nothing, and base images rarely drift overnight. A pull
request behind `main` is brought up to date and passes `./ci-local.sh` (the
same jobs, on the working tree) before it is merged (README, "Continuous
Integration"). Apps made from the template inherit the triggers. Accepted:
nothing checks `main` itself between weekly runs, and the deploy timer ships
each merge unchecked. *Revisit when:* several people merge in parallel (then
a merge queue), or Actions minutes stop being scarce.

**A private app batches pull requests through `next`, which runs no CI; the
template does not** (user, 2026-12-22). Batching was written down but left to
memory, and the first app ran out of its 2,000 free minutes again: in 20 days
18 pull requests were pushed 46 times at about 27 billable minutes each, and
Dependabot's cost 430 more. An app with a `next` branch opens its pull
requests there, and about every 3 of them one goes to `main` after a full
`./ci-local.sh` (`.claude/rules/ci.md`, "The batch"); its Dependabot version
updates come monthly, into `next`. The template is public, where standard
runners are free, so it keeps CI on every pull request and weekly updates.
Deploy smoke, a third of a run, is skipped in both on a pull request that
changes no deployment file. Accepted: in an app, a break between two pull
requests can show up only at the batch and `main` lags; in both, a deploy
broken by a file the job does not look for waits for the weekly run. *Not
chosen:* a self-hosted runner, which works only while its machine is on.
*Revisit when:* private repositories' minutes stop being scarce.

**Dependabot's minor and patch updates merge without a person; the rest
wait** (user, 2026-12-23, issue #256). A few arrive every week, and the
7-day cooldown and the required checks already guard them; merging each by
hand only left them waiting. Security fixes skip the cooldown and follow the
same rule. Majors wait because they need reading, and the `db` and `redis`
images because merging may deploy, and those need a dump or a paused deploy
timer first. GitHub Actions updates wait because `GITHUB_TOKEN` can't merge a
change to a workflow file. Accepted: two updates that each pass can merge
without being tested together, since "up to date before merging" stays off
and Dependabot rebases only on a conflict; the next pull request's run or
the weekly one shows it. *Not chosen:* a personal access token or a GitHub
App, which could merge the workflow files too, for a stored secret with write
access. *Revisit when:* an auto-merged update breaks `main`.

**Library choices kept on purpose.** Each was weighed against the
alternative named; *Revisit when* is per item.
- *axios, not a `fetch` wrapper.* The api client relies on its interceptors,
  `error.config` for retrying the original request, JSON and non-2xx
  handling, and the `err.response.{status,data}` shape that
  `getErrorMessage`, `AccountPage` and the tests read. It costs 23 KB
  gzipped. *Revisit when:* the client needs streaming or `AbortSignal` beyond
  what axios offers, or a major release changes the interceptor API.
- *ua-parser names a session's device* (user, 2026-11-20). About 1.1 MB with
  its `ua-parser-builtins` regexes, about 1 ms a parse; a hand-written regex
  would name devices worse as user agents change. The regexes release
  monthly, so Dependabot bumps it monthly. *Revisit when:* the account page
  stops naming devices, or reduced User-Agent strings leave too little to
  parse.
- *The requirements check stays a test, not deptry.*
  `tests/unit/test_requirements.py` checks that `requirements.in` lists every
  package the backend imports; deptry needs a `pyproject.toml` section the
  backend doesn't otherwise have. *Revisit when:* an unused package slips
  into `requirements.in`, or the backend gets a `pyproject.toml`.
- *Python import contracts stay a custom test, not import-linter.*
  `tests/unit/test_import_rules.py` does what its `layers` and `protected`
  contracts do and finds new features by itself; import-linter (2.15) skips
  packages without an `__init__.py`, so it would need five empty ones, a
  scaffold step per feature, and five dev packages. *Revisit when:* the
  feature packages get `__init__.py` for another reason, or the rules outgrow
  the test (more layers, per-feature exceptions).
- *Frontend folder rules stay a custom ESLint rule, not
  `eslint-plugin-boundaries`.* `relative-within-folder` (about 25 lines) and
  the `@/` patterns enforce the one-way imports; `boundaries` would need
  `eslint-plugin-import`'s resolvers for the `@/` alias, and the planted
  tests would stay anyway. *Revisit when:* the rules outgrow the custom rule.
- *The color guard stays a Vitest test, not stylelint.*
  `styles/__tests__/stylesheets.test.ts` also refuses unused and undefined
  tokens, which stylelint does not cover, and stylelint would add a CLI, a
  config and a CI step. *Revisit when:* the CSS needs rules a stylelint
  preset already has, or the hand-written check misses a case.
- *pytest-cov stays.* Plain `coverage run` would save one small package for a
  rewrite of `run_tests.sh`'s flags. *Revisit when:* pytest-cov lags a pytest
  major release.
- *The JSON log formatter stays hand-written.* `JsonFormatter` is a few
  lines; `python-json-logger` would add a dependency for nothing the app
  needs. *Revisit when:* a log service needs a specific schema (Elastic ECS,
  Datadog), lines need tracing ids, or the formatter grows past about 40
  lines.
- *The API's types come from JSON Schema, not OpenAPI*
  (`export_schemas.py`, `npm run api-types`). Pydantic writes JSON Schema
  itself, nothing reads an OpenAPI document, and openapi-typescript requires
  TypeScript 5. The types cover bodies, not routes. *Revisit when:* the API
  needs published docs or a typed client per route.
- *No `engines` field, the `react-router-dom` package, unhashed Python
  locks.* CI and Docker pin one Node major (`check_versions.py`), the shim
  costs nothing at runtime, and Dependabot plus exact pins cover the locks.
  *Revisit when:* a contributor hits a Node mismatch, React Router drops the
  shim, or a supply-chain incident touches PyPI.

**Ruff's `select` lists every rule in full.** Ruff's own default set is far
wider than pyflakes (`I`, `SIM`, `B`, `RUF`, `UP` and about 30 more
families) and changes between releases, so `extend-select` would turn on
whatever the installed ruff defaults to. *Revisit when:* the repo chooses to
adopt ruff's defaults.

**No mutation-testing tool.** New tests are mutation-checked by hand (`.claude/rules/tests.md`). *Revisit when:* the suites grow past what spot checks can
cover; mutmut and Stryker are the candidates (SOURCES.md, Testing).

**Dev keeps a debug toggle.** `.env.dev` turns Flask debug on; `FLASK_DEBUG=0
./run_dev.sh` turns it off for one run. Production forces it off in
`ProductionConfig`.
