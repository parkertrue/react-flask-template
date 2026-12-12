# Nginx

## Modes (`servers/`, `server-mode.sh`)

- `NGINX_MODE` picks one at container start; any other value stops the container. Only `NGINX_*` variables are substituted into the templates.
- `tls` (the default, every compose file's): nginx is the edge, with an HTTP→HTTPS redirect, TLS and HTTP/2. `behind-proxy`, for a container platform (`docs/deployment.md`, "Deploying to a Platform"): plain HTTP behind a load balancer that terminates TLS, redirecting when its `X-Forwarded-Proto` isn't `https`.
- In both, a catch-all server drops any other Host or a bare IP; `behind-proxy`'s still answers `/api/health`, since a load balancer's health check names the target's address.
- `NGINX_TRUSTED_PROXIES` (CIDRs) takes the client's address from `X-Forwarded-For` (the rightmost one outside them): `behind-proxy` requires it, `tls` takes it for a CDN; a malformed range or one of every address stops the container. nginx forwards the resolved address alone, so the backend's `TRUSTED_PROXY_COUNT` stays 1 in both.
- CI renders both modes; the Platform smoke job runs a `behind-proxy` nginx beside the backend in one network namespace, as a platform's task does.

## The app's server (`app_server.conf`)

- HTML is `no-cache`; Vite's content-hashed `/assets/` are cached for a year. `/favicon.ico` is a 404 rather than the page.
- `/api/` has a 2s connect timeout, so a stopped backend fails fast, and the 16 KB body cap the backend's `MAX_CONTENT_LENGTH` matches.
- Per-IP limits on `/api` and on the page, so one client cannot flood the access log; `/assets/` is unlimited, since HTTP/2 counts every stream as a connection. The rates are rendered from `NGINX_*_RATE` (production defaults in `nginx/Dockerfile`; the test stack relaxes the auth rate for E2E).
- Upstream 500/502/504 and nginx's own 413 and 429 get JSON bodies in the API's error shape, keeping the status: 502/504 (a stopped or restarting backend) answer `SERVICE_UNAVAILABLE`, as the backend would.

## Logging (`nginx.conf`)

- The access log is the stack's only one (gunicorn keeps none): one JSON object per line with a `request_id`, sent to the backend as `X-Request-ID`.
- The path and Referer are logged without their query strings, so a link's token never lands in the log, even from the requests the page then makes; long fields are cut short, so long lines cannot roll the log over.
- Only one refused (429) request in 100 is logged, and refusals stay out of the error log, so one client takes minutes, not seconds, to roll Docker's log over. `nginx.spec.ts` checks both. A 413, 502 or 504 still writes an error-log line with the query string.

## Upstream and headers

- The backend upstream is a fixed address on the edge network, with no DNS: a recreated backend takes the same address and is reached the moment it listens, where a lookup by name could fail mid-swap and leave nginx without it for about 30s. That allows one backend container (docs/decisions/deploy-and-infrastructure.md).
- Every location includes `security_headers.conf`, directly or through `resource_headers.conf`, because a location that declares its own `add_header` inherits none from the server block.
- Everything but the page (the API, its JSON errors, `/assets/`) gets `resource_headers.conf`'s CSP that allows nothing, so a response opened directly in a tab cannot run scripts or be framed. Files in `public/` are served by `/` with the page's CSP.
