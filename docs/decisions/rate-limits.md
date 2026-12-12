# Rate limits

Accepted trade-offs: what goes here, the entry format and how audits use it are in [README.md](README.md).

**No per-IP quota on the whole API.** Only the auth and account routes
`backend/app/auth/CLAUDE.md` lists have Flask limits; users sharing an address (offices,
carrier NAT) would lock each other out. nginx's per-IP `limit_req`/`limit_conn`
on `/api` is the coarse backstop.

**Rate limits fall back to per-worker memory while Redis is down.** Limits get
looser (per worker, reset on restart) instead of every limited route failing.

**Flask rate limits are off in E2E.** E2E registers dozens of accounts from
one address, so the E2E backend runs `IntegrationConfig` with limits off. The
keying on the client IP is unit-tested with hand-made headers, the Redis
counters are integration-tested, and CI's Platform smoke job runs the
load balancer → nginx → Flask path in `behind-proxy` mode with the production
config; `tls` mode's path runs only in production. *Revisit when:* a
deployment exists, or the proxy chain changes (a CDN hop, a second proxy).

**nginx's per-IP limits are per nginx.** On a platform, each task runs its
own nginx, so three tasks give one client three times the `limit_req`/
`limit_conn` budget. The backend's own limits count in Redis and stay exact;
exact limits at the edge belong to the load balancer's WAF. *Revisit when:* a
deployment runs enough tasks that the multiplied budget matters.

**nginx logs a 1-in-100 sample of refused requests.** A client over a rate
limit gets its 429, and nginx writes an access line for one refusal in 100,
picked by `request_id`; refusals leave the error log entirely
(`limit_req_log_level info`). Logging every refusal let one client roll
Docker's 30 MB over in about 4 seconds. Logging none was rejected too: nginx's
429s never reach Flask, so nothing would show that a flood happened or where
from. The cost: exact counts are lost, and a single 429 a real user got is
likely not logged. `nginx.spec.ts` checks both halves. *Revisit when:* logs
are shipped off the host (then log every refusal).
