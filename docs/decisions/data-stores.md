# Data stores

Accepted trade-offs: what goes here, the entry format and how audits use it are in [README.md](README.md).

**MySQL only.** The template runs on MySQL 8.4, bundled or managed. Another
engine would be a project of its own: the driver and its connect args, the
migrations, the MySQL-only integration tests, and case-insensitive email
matching, which MySQL's collation gives for free. *Revisit when:* a
deployment needs a provider or host without MySQL.

**External services: one database user is not enough, and the bundled
services are known by name.** In production the backend refuses to start
when `DATABASE_URL`'s user holds more than row rights, with no opt-out, so a
provider that offers a single database user is unsupported (user,
2026-10-21). TLS is required for any host but `db` and `redis`, so renaming
those services means editing `config.py` too. One gap stays: a
`MIGRATION_DATABASE_URL` set on the backend itself wins over `DATABASE_URL`,
and the app then runs as the schema's owner; only the compose files'
`environment:` lists keep it on `migrate`. *Revisit when:* a deployment needs
a provider with one user, or the backend is run by something other than the
compose file.

**No TLS between containers on one host.** The bundled MySQL and Redis
traffic stays on the `internal` network, and anyone who can sniff that bridge
already has root on the host. Off-host (any host but `db` or `redis`),
`ProductionConfig` requires TLS. *Revisit when:* the bundled services are
spread across hosts, since an overlay network keeps the names `db` and
`redis`, so `ProductionConfig` would not ask for TLS.

**Encryption at rest is the host's job.** The MySQL volume, Redis's files
and backups are protected by encrypting the disk they sit on (LUKS or the
OS's equivalent, a cloud provider's default) and backups before they leave
the host. The app encrypts no columns: its key would sit in the same
environment as the database URL, guarding only against a stolen disk or
backup, which disk encryption already covers. *Revisit when:* a field must
stay unreadable to whoever runs the database (then column encryption with a
key held outside the app's environment).

**No production data in dev, scrubbed or not.** Scrubbed data that can still
be linked to a person is still personal data under GDPR, a developer's
machine is less protected than the server, note content is free text no
scrubber cleans reliably, and every new column of personal data would have
to join the scrubber's list. If dev needs volume or edge cases, generate them
(a dev-only seed command that refuses production); one user's bug is
reproduced on the server, with their consent. *Revisit when:* dev needs
something only real data shows.
