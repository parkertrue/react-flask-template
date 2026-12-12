#!/usr/bin/env bash
# Renders nginx's templates the way the container does at start, in the image
# nginx/Dockerfile pins, then nginx -T checks the result and dumps it as one
# file per NGINX_MODE into the directory given (CI's Nginx config job and
# ci-local.sh, which then lint the dumps with gixy). The NGINX_* values are
# nginx/Dockerfile's defaults, and the backend address docker-compose.yml
# gives it. A bad mode or trusted range must stop the container
# (nginx/server-mode.sh).
#
#   .github/scripts/check_nginx.sh <output dir>
set -euo pipefail

# Git Bash would rewrite the container paths below into Windows paths, so
# turn that off and hand openssl and docker Windows paths there (pwd -W)
export MSYS_NO_PATHCONV=1
here() { pwd -W 2>/dev/null || pwd; }

out=${1:?usage: check_nginx.sh <output dir>}
mkdir -p "$out"
out=$(cd "$out" && here)
cd "$(dirname "$0")/../.."
root=$(here)

# nginx -T only needs a pair to load; nginx/certs/ is gitignored and may hold
# real ones, so use a throwaway pair
openssl req -x509 -nodes -days 1 -newkey rsa:2048 \
  -keyout "$out/privkey.pem" -out "$out/fullchain.pem" \
  -subj "/CN=localhost" 2>/dev/null

image=$(sed -n 's/^FROM \(nginx:[^ ]*\).*/\1/p' nginx/Dockerfile)
render() {
  docker run --rm \
    -e NGINX_ENTRYPOINT_QUIET_LOGS=1 -e NGINX_ENVSUBST_FILTER='^NGINX_' \
    -e NGINX_SERVER_NAME=example.com \
    -e NGINX_AUTH_RATE=20r/m -e NGINX_API_RATE=30r/s -e NGINX_PAGE_RATE=10r/s \
    -e NGINX_BACKEND_ADDRESS=10.217.0.10 "$@" \
    -v "$root/nginx/nginx.conf:/etc/nginx/nginx.conf:ro" \
    -v "$root/nginx/proxy_params.conf:/etc/nginx/proxy_params.conf:ro" \
    -v "$root/nginx/security_headers.conf:/etc/nginx/security_headers.conf:ro" \
    -v "$root/nginx/resource_headers.conf:/etc/nginx/resource_headers.conf:ro" \
    -v "$root/nginx/app_server.conf:/etc/nginx/app_server.conf:ro" \
    -v "$root/nginx/templates:/etc/nginx/templates:ro" \
    -v "$root/nginx/servers:/etc/nginx/servers:ro" \
    -v "$root/nginx/server-mode.sh:/docker-entrypoint.d/25-server-mode.sh:ro" \
    -v "$out/fullchain.pem:/etc/nginx/certs/fullchain.pem:ro" \
    -v "$out/privkey.pem:/etc/nginx/certs/privkey.pem:ro" \
    "$image" nginx -T
}

render -e NGINX_MODE=tls > "$out/nginx-tls.conf"
render -e NGINX_MODE=behind-proxy -e NGINX_TRUSTED_PROXIES='10.0.0.0/16, 2600:1f18::/40' \
  > "$out/nginx-behind-proxy.conf"
grep -q 'set_real_ip_from 2600:1f18::/40;' "$out/nginx-behind-proxy.conf"
for bad in NGINX_MODE=edge NGINX_MODE=behind-proxy \
           NGINX_TRUSTED_PROXIES=0.0.0.0/0 'NGINX_TRUSTED_PROXIES=10.0.0.0/8;x'; do
  if render -e NGINX_MODE=tls -e "$bad" > /dev/null 2>&1; then
    echo "nginx started with $bad" >&2
    exit 1
  fi
done
echo "Rendered and checked: $out/nginx-tls.conf, $out/nginx-behind-proxy.conf"
