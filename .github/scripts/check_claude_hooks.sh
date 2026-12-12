#!/usr/bin/env bash
# Proves each Claude Code hook in .claude/hooks/ still fires and still lets
# the rest through, on planted cases: the input Claude Code would send is
# piped in, and the exit code, the output and the planted file are checked.
#
#   bash .github/scripts/check_claude_hooks.sh guard     no tools needed
#   bash .github/scripts/check_claude_hooks.sh backend   ruff and mypy
#   bash .github/scripts/check_claude_hooks.sh frontend  frontend/node_modules
#
# With no argument it runs all three. Each planted file is untracked, under
# backend/app/ or frontend/src/, and removed again on exit.
set -uo pipefail

cd "$(dirname "$0")/../.." || exit 1
ROOT=$(pwd -W 2>/dev/null || pwd)
HOOKS=.claude/hooks
FAILURES=0
OUT=$(mktemp)
ERR=$(mktemp)
PLANTS=()
trap 'rm -f "$OUT" "$ERR" "${PLANTS[@]}"' EXIT

# run <hook> <json>: runs the hook on that input, keeping its exit code in
# $code and its output in $OUT and $ERR
run() {
  printf '%s' "$2" | bash "$HOOKS/$1" >"$OUT" 2>"$ERR"
  code=$?
}

# expect <case> <condition...>: records a failure, with the hook's output,
# when the condition does not hold
expect() {
  local name=$1
  shift
  if "$@"; then
    echo "ok    $name"
  else
    echo "FAIL  $name (exit $code)"
    sed 's/^/      stdout: /' "$OUT"
    sed 's/^/      stderr: /' "$ERR"
    FAILURES=$((FAILURES + 1))
  fi
}

asks() { [ "$code" = 0 ] && grep -q '"permissionDecision":"ask"' "$OUT"; }
passes() { [ "$code" = 0 ] && [ ! -s "$OUT" ]; }
blocks() { [ "$code" = 2 ] && grep -q "$1" "$ERR"; }
has() { grep -q "$1" "$2"; }
lacks() { ! grep -q "$1" "$2"; }

bash_input() {
  # The command is JSON-escaped by hand: quotes and backslashes only
  local cmd=${1//\\/\\\\}
  cmd=${cmd//\"/\\\"}
  printf '{"hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"%s","description":"x"},"cwd":"%s"}' "$cmd" "$ROOT"
}
edit_input() {
  printf '{"hook_event_name":"PostToolUse","tool_name":"Edit","tool_input":{"file_path":"%s/%s"},"cwd":"%s"}' "$ROOT" "$1" "$ROOT"
}
stop_input() {
  printf '{"hook_event_name":"Stop","stop_hook_active":%s,"cwd":"%s"}' "$1" "$ROOT"
}
plant() {
  PLANTS+=("$1")
  printf '%b' "$2" >"$1"
}

guard() {
  local cmd
  for cmd in 'cat .env.prod' 'docker compose --env-file .env.prod up -d' \
    './deploy.sh' 'cd /srv/app && bash deploy.sh' 'git status\n./deploy.sh' \
    'docker compose up -d' 'docker-compose -f docker-compose.yml ps' \
    'cat .env.deploy' 'openssl rsa -in nginx/certs/privkey.pem'; do
    run guard.sh "$(bash_input "$cmd")"
    expect "guard asks: $cmd" asks
  done
  for cmd in 'cp .env.prod.example /tmp/x' 'grep -n deploy.sh README.md' \
    'docker compose --env-file .env.dev -f docker-compose.dev.yml up' \
    'docker compose --env-file .env.test -f docker-compose.test.yml down -v' \
    'git diff docker-compose.yml' 'ls nginx/certs'; do
    run guard.sh "$(bash_input "$cmd")"
    expect "guard passes: $cmd" passes
  done
}

backend() {
  local py=backend/app/hook_plant_check.py
  plant "$py" '"""Planted by check_claude_hooks.sh."""\n\nimport os\n\nprint(undefined_name)\n'
  run lint-edited.sh "$(edit_input "$py")"
  expect 'lint reports what ruff cannot fix' blocks F821
  expect 'lint fixes what ruff can (the unused import)' lacks '^import os' "$py"

  plant "$py" '"""Planted by check_claude_hooks.sh."""\n\nX = 1\n'
  run lint-edited.sh "$(edit_input "$py")"
  expect 'lint passes a clean Python file' passes
  run lint-edited.sh "$(edit_input README.md)"
  expect 'lint leaves other files alone' passes

  export TYPECHECK_SIDES=backend
  run typecheck-on-stop.sh "$(stop_input false)"
  expect 'stop passes clean changes' passes
  plant "$py" '"""Planted by check_claude_hooks.sh."""\n\nX: int = "not an int"\n'
  run typecheck-on-stop.sh "$(stop_input false)"
  expect 'stop sends Claude back on a mypy error' blocks 'backend type check failed'
  run typecheck-on-stop.sh "$(stop_input true)"
  expect 'stop reports but lets a retry stop' has 'backend type check failed' "$ERR"
  expect '  ... with exit 0' [ "$code" = 0 ]
  unset TYPECHECK_SIDES
}

frontend() {
  local ts=frontend/src/hookPlantCheck.ts
  plant "$ts" 'export function f(a: number): number {\n  let x = a\n  return x\n}\nasync function g(): Promise<void> {}\ng()\n'
  run lint-edited.sh "$(edit_input "$ts")"
  expect 'lint reports what eslint cannot fix' blocks no-floating-promises
  expect 'lint fixes what eslint can (prefer-const)' has 'const x = a' "$ts"

  plant "$ts" 'export const x = 1\n'
  run lint-edited.sh "$(edit_input "$ts")"
  expect 'lint passes a clean TypeScript file' passes

  export TYPECHECK_SIDES=frontend
  run typecheck-on-stop.sh "$(stop_input false)"
  expect 'stop passes clean changes' passes
  plant "$ts" 'export const x: number = "not a number"\n'
  run typecheck-on-stop.sh "$(stop_input false)"
  expect 'stop sends Claude back on a tsc error' blocks 'frontend type check failed'
  unset TYPECHECK_SIDES
}

[ $# -gt 0 ] || set -- guard backend frontend
for part in "$@"; do
  case "$part" in
    guard | backend | frontend) "$part" ;;
    *) echo "Unknown part: $part" >&2; exit 2 ;;
  esac
done

if [ "$FAILURES" -gt 0 ]; then
  echo "$FAILURES hook case(s) failed"
  exit 1
fi
echo 'Every hook case passed'
