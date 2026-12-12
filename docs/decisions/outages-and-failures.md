# Outages and failures

Accepted trade-offs: what goes here, the entry format and how audits use it are in [README.md](README.md).

**A Redis outage still costs a few seconds once per reconnect window.** Every
call a request makes to Redis (the token store, the job queue, and the
session check on every signed-in request) shares one breaker per worker
process (`redis_unreachable`): once a call fails to connect, each fails at
once for `RECONNECT_INTERVAL_SECONDS` (5 s), then one call probes again. The
probe pays the 1 s lookup of the stopped container's name twice (the
client's one retry, kept so a connection Redis dropped is replaced unseen),
and a rate-limited route adds Flask-Limiter's own probe. Measured: a login on
the probe answers 503 in about 4 s at worst, a signed-in request 200 in up to 3 s;
the rest of the window is as fast as with Redis up. A no-retry probe client
would save about 1 s for more breaker code. *Revisit when:* a readiness check
or alert exists for Redis, or users see these delays outside an outage.

**`/api/health` is liveness only.** It answers 200 while MySQL or Redis is
down; the routes that need them answer 503 instead. The backend does not
start serving until `wait_for_services.py` has reached MySQL and Redis and
checked its grants, and a load balancer that drops every task during a
database outage turns 503s into 502s. *Revisit when:* a deploy needs to catch
a commit that starts but cannot serve (then a smoke request after the health
check, in `deploy.sh`), or a platform must stop routing to a task that lost
its database.

**A write the client was told failed may still have committed.** When a
commit stalls inside MySQL, the query timeout or nginx's 60s gives up and the
client gets a 503 or 504, but MySQL can finish the commit later, so a retry
repeats the write (a duplicate note, or a 409 for an account that was in fact
created). Plain CRUD takes this. Where a duplicate does harm (payments,
orders, sent messages), use an idempotency key stored with the row under a
unique (owner, key) index in the same transaction; a key kept only in Redis
would not catch this case. Two more cases:
- *A refresh.* A stall past 60s during `/auth/refresh` can rotate the token
  in a response no one receives, and the device is signed out at its next
  refresh. A grace window for the previous token would weaken one-time
  rotation.
- *Account deletion* revokes every session before it deletes the `users` row,
  so a stalled delete has already signed the user out, and the account may or
  may not be gone; nothing is half deleted, since the row and its cascade go
  in one statement.

*Revisit when:* a feature's writes must never repeat, users report sign-outs
after slow responses or refresh moves behind a shorter timeout, or deletion
gains a step outside that statement (files in object storage, a third-party
account), which must then run only after the commit.
