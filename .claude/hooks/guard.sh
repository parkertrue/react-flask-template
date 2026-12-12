#!/usr/bin/env bash
# PreToolUse hook for Bash: asks first, even in auto mode or for a command
# the allow list covers, before a command that touches production. That
# means one naming .env.prod (not .env.prod.example), .env.deploy or
# privkey.pem; one running deploy.sh; and a docker compose command naming no
# dev or test compose file, since a bare `docker compose` in the root reads
# the production docker-compose.yml. Anything else passes untouched.
#
# Plain bash and grep, no JSON parser: it runs before every command. A false
# match costs one prompt.
set -uo pipefail

input=$(cat)

# The command field, still JSON-escaped (enough to match on); the whole
# input if it cannot be picked out
cmd=$(printf '%s' "$input" | grep -oE '"command"[[:space:]]*:[[:space:]]*"([^"\\]|\\.)*"' | head -n 1)
cmd=${cmd#*:}
cmd=${cmd#"${cmd%%[![:space:]]*}"}
cmd=${cmd#\"}
cmd=${cmd%\"}
[ -n "$cmd" ] || cmd=$input

# Where a command can start: the beginning, a new line (still escaped, \n),
# or after ; & | ( or sudo
start='(^|[;&|(]|\\n|sudo)[[:space:]]*'

reason=
if printf '%s' "$cmd" | grep -qE '\.env\.prod($|[^.A-Za-z0-9_])'; then
  reason='it names .env.prod, the production secrets'
elif printf '%s' "$cmd" | grep -qE '\.env\.deploy'; then
  reason='it names .env.deploy, the state of the last production deploy'
elif printf '%s' "$cmd" | grep -qE 'privkey\.pem'; then
  reason='it names privkey.pem, a TLS private key'
elif printf '%s' "$cmd" | grep -qE "${start}((ba)?sh[[:space:]]+)?([^[:space:]]*/)?deploy\.sh"; then
  reason='it runs deploy.sh, which deploys to production'
elif printf '%s' "$cmd" | grep -qE "${start}(docker[[:space:]]+compose|docker-compose)([[:space:]]|$)" &&
  ! printf '%s' "$cmd" | grep -qE 'docker-compose\.(dev|test)\.yml'; then
  reason='it runs docker compose without naming docker-compose.dev.yml or docker-compose.test.yml, so it reads the production docker-compose.yml'
fi

if [ -n "$reason" ]; then
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"Production guard (.claude/hooks/guard.sh): %s"}}\n' "$reason"
fi
exit 0
