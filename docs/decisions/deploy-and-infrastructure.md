# Deploy and infrastructure

Accepted trade-offs: what goes here, the entry format and how audits use it are in [README.md](README.md).

**One backend container, at a fixed address.** nginx connects to the
backend's fixed address on the edge network, not its name, so a recreated
backend is reached the moment it listens; by name, Docker's DNS could fail
mid-swap and leave nginx without it for about 30s. Two containers cannot
share the address, so `--scale backend=N` is out; scale with
`WEB_CONCURRENCY` and the CPU limit. *Revisit when:* one backend container is
no longer enough (then several fixed addresses in the upstream, or a reload
of nginx after every deploy).

**A deploy is not zero-downtime.** `deploy.sh` stops the old backend before
the new one starts, so the API answers a JSON 502 or 504 until it listens
(8.5 s on a 4 GB VM), and connections are refused for about a second while
nginx is replaced. A commit that changes the bundled `db` or `redis`
restarts it under the running app, which answers 503 meanwhile. *Revisit
when:* a deploy's API gap matters to users (then two backends, started one
after the other).

**Deploys build on the server, not in CI.** The images that run are a second
build of the tree CI tested: branch protection ran every check on it, and the
lockfiles pin what the build installs. A registry fed by CI would mean public
images (distribution, see `licensing.md`, "Images are run, not distributed") or a per-package
setup and registry login on every server. The cost: servers need internet
access and memory for the frontend build, and a base image's fix arrives only
with the next deployed commit (`build --pull`); a rollback reuses its images.
*Revisit when:* an image must be byte for byte the one tested, servers are too
small to build, a base-image fix has to ship with no commit, or deploys move to
a platform that pulls from a registry.

**The bundled MySQL and Redis images change only with a tag bump.**
`deploy.sh` doesn't pull `db`'s and `redis`'s images, so an upstream rebuild
of a pinned tag never restarts them under the running app; a commit that
changes their tag (Dependabot) or settings does. Most real deployments use
managed services, which their providers patch. *Revisit when:* a reachable
CVE in either is fixed by a same-tag rebuild.

**Deploys trust GitHub's `main`.** `deploy.sh` deploys any commit on
`origin/main`, and `--latest` on a timer does so unattended, so whoever can
push or merge to `main` (a stolen GitHub session included) runs code on the
server as the deploy user. Branch protection is the only gate. A signature
check on the server would only help with commits signed by a key GitHub never
holds, so every merge would have to be made and signed locally. *Revisit
when:* the timer runs on a host with real data (then signed merges and
`git verify-commit` against an `allowed_signers` file, or a deploy that waits
for a person's approval).

**PRs need not be up to date with `main` to merge** (user, 2026-11-19).
Branch protection requires the status checks but leaves "Require branches to
be up to date before merging" off. On, every merge put every other open PR
behind, each needing a rebase and a ten-minute CI run. Git still refuses a
conflicting PR, and since CI no longer runs on `main` after a merge (`tooling-and-dependencies.md`,
"CI runs on pull requests"), a PR that is behind `main` gets `main` merged
into it and passes `./ci-local.sh` before it is merged (user, 2026-12-11),
which costs no Actions minutes. The risk accepted: that rule is followed by
hand, so a PR merged behind without it can land a combination no run tested,
found only by the weekly run; and `deploy.sh` rolls back a release that does
not start. A merge queue is offered only to organisation-owned
repositories. *Revisit when:* several people merge in parallel, or the
repository moves to an organisation (then use a merge queue).

**`--provenance=false` stays a flag.** Without it, every rebuild gets a new
image ID and a hand-run `up -d` replaces containers though nothing changed.
`provenance: false` under `build:` is honored only since Compose 5.5.1, and
some versions refuse the whole file over it (GitHub's `ubuntu-24.04` runner,
2026-11-06), which would stop the stack and `deploy.sh`; the flag is accepted
everywhere. *Revisit when:* every Compose a deployment could run, CI's runner
included, accepts and honors the key.

**No IPv6 at the edge.** nginx publishes 80 and 443 on IPv4 only
(`0.0.0.0`, `check_compose.py`), so an IPv6 visitor falls back to IPv4 and a
server publishes no AAAA record. Published on `[::]`, Docker's proxy would
relay every IPv6 visitor from the `edge` gateway's address, one rate-limit
bucket a stranger's wrong passwords could lock. Real IPv6 needs IPv6 on
`edge` and per-address limits keyed on the visitor's /64. Behind a
dual-stack load balancer (`behind-proxy`) the limits key on a single IPv6
address today: the per-account login limits hold, the per-address ones can be
dodged. *Revisit when:* a deployment needs IPv6 at nginx, or runs behind a
dual-stack load balancer (then the /64 keying, in nginx and in Flask).

**No nginx healthcheck.** Compose never restarts an unhealthy container and
nothing depends on nginx, so a healthcheck would do nothing. Without one,
`up --wait` reports a crash-looping nginx healthy; `deploy.sh` catches that by
checking `/api/health` through nginx. *Revisit when:* a monitor or
orchestrator acts on container health.

**gixy-ng skips `hsts_header` and `try_files_is_evil_too`.** HSTS is
meaningless on the port-80 redirect server (RFC 6797 8.1) and is asserted
over HTTPS by `e2e/nginx.spec.ts`; the `try_files` warning is a performance
opinion that doesn't matter for a few static files. See the `nginx` job in
`.github/workflows/ci.yml`.

**Docker Bench warnings the stack has on purpose** (CIS Docker 1.6.0, test
VM, 2026-11-05). 4.1: `db` and `redis` start as root, but run MySQL and Redis
as their own users, and nginx's master stays root to bind 80 and 443 and read
the key, its workers not. 5.4: nginx adds `DAC_READ_SEARCH`, to read the
mode-600 key whoever owns it on the host. 5.8, 5.9, 5.14: nginx publishes 80
and 443 on every IPv4 address; it is the edge. 4.6: health checks live in the
compose file, and a platform takes its own. 4.5: Docker Content Trust is off;
the images are built on the server, never pulled. 5.13 and capabilities for
`db` and `redis`: writable root filesystems and Docker's default
capabilities, since their processes are not root and the official
entrypoints write and `chown` on first start. Sections 1-3 are the host's.
*Revisit when:* the images or their users change, or a newer CIS Docker
benchmark adds a container check.

**Unreachable CVEs in the images are low.** A scanner's finding in an image's
OS package (libexpat or libtiff in `nginx:*-alpine`; in the MySQL image, the
gosu binary, MySQL Shell's Python packages, DTLS-only OpenSSL CVEs) counts
only if this configuration can reach it: a loaded module uses it, or visitor
input reaches it. gosu runs once at start with no network, mysqlsh is never
run, and MySQL speaks TLS over TCP only. Unreachable ones are fixed by the
upstream image's rebuilds (`build --pull`) or a tag bump, not by
`apk upgrade` in a Dockerfile, which makes builds unrepeatable (hadolint
DL3017). The libraries the stack uses (OpenSSL, musl, zlib, pcre2) are judged
per CVE: a bug in compiling a regex reaches only the config's patterns, one
in matching reaches visitor input. *Revisit when:* an nginx module that uses
such a library is enabled (XSLT, image filter), the CVE is in MySQL's TLS or
authentication path, or the compose file starts running mysqlsh.

**Generic server operations are out of scope.** The template documents what
depends on how it is built (restarts, its MySQL volume's dump and restore,
what its init script and secrets do on rotation, `deploy.sh`), and leaves
what any Docker host needs to the tools made for it: alerts and uptime
checks, host metrics, log shipping, scheduled and off-host backups,
point-in-time recovery (a managed database), host hardening and its audits
(Lynis, Docker Bench, CIS). `docs/deployment.md`, "Operating in Production",
says what is not included and which tool to reach for; audits report a
missing one only where those docs fail to name it. *Revisit when:* a gap's
answer comes to depend on how this template is built.

**Keeping and shipping logs belongs to the platform.** The app and nginx log
to stdout, which a managed platform's log service ships off the host. On the
bundled Compose deployment, Docker's 3 × 10 MB per container is all there
is: it caps by size, not age, and goes with its container, so the logs reach
back to the last deploy at most. nginx's short access lines, page rate limit
and refusal sampling make rolling it over slow for one client (about 13
minutes flooding one zone) but not impossible for many. Keeping logs past a
deploy is generic server operations: "Not Included" names the tools
(journald in an untracked `docker-compose.override.yml`, Loki, Fluent Bit,
CloudWatch) rather than the template building one (user, 2026-11-05). The
docs say why it matters here: `account_deleted` events are the only record of
which accounts a restore brings back. *Revisit when:* keeping those events
past a deploy comes to need something only this template can provide.

**Email: SMTP to a managed provider, plain text, sent by the worker alone**
(user, 2026-11-09). `backend/app/utils/mail.py` speaks SMTP, which every
provider accepts, so no provider's API or webhooks are wired in and the app
does not act on bounces or complaints. Production requires TLS. Emails are
plain text: every client shows it, with no tracking, remote images or markup.
Only the worker holds the mail server's password. Nothing caps the app's
outgoing mail as a whole: the limits on whatever queues an email bound one
requester, and the provider's sending limits the rest. *Revisit when:* a
provider warns about or suspends the account over bounces or complaints
(then handle its bounce webhook and stop mailing those addresses), an email
needs HTML, or a flood of requests gets past the per-requester limits.

**Background jobs: Dramatiq, with the worker on a Redis user of its own that
may run KEYS** (user, 2026-11-09). RQ was passed over because a message names
any importable function, so a write to Redis would run code in the worker,
which holds `SECRET_KEY` and the database password; Celery for its weight.
Dramatiq runs only declared actors with JSON arguments, and each message is
signed and checked first (`SignedMessages`), under a key derived from
`SECRET_KEY` for jobs alone (`utils/keys.py`), which nothing the app shows in
Redis or the log is made with, so a Redis password alone can neither run a
job nor choose its arguments; a replayed message only repeats an email the
app asked for, with links minted in the state it was asked under. The
broker's upkeep calls `KEYS`, which `-@dangerous` refuses, so the worker
connects as `worker` (only `dramatiq` and `dramatiq:*`, plus `+keys`) and the
app's broker never runs the upkeep (`maintenance_chance=0`). `KEYS` reveals
no more than `SCAN`, which both users have; it blocks Redis a few
milliseconds per hundred thousand keys, on about one worker call in a
hundred. *Revisit when:* Dramatiq's upkeep stops calling `KEYS` (drop
`+keys`), or the keyspace reaches millions of keys.
