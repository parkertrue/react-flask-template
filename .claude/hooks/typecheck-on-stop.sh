#!/usr/bin/env bash
# Stop hook: before Claude ends its turn, type-checks each side the
# uncommitted changes (untracked files included) touch, as CI does:
#   - a backend .py file: mypy, from backend/ (strict, backend/mypy.ini)
#   - a frontend .ts/.tsx file, tsconfig*.json or package.json:
#     npm run typecheck, from frontend/
# Errors send Claude back to fix them (exit 2), once: when the stop is
# already a retry (stop_hook_active), they are reported and the stop goes
# ahead, so a check Claude cannot satisfy never loops.
# A side whose changes already passed is not checked again: a stamp under
# the git directory records the changes it last passed. A checkout whose
# tools are not installed yet (./dev-setup.sh) is skipped. Changes committed
# during the turn are not seen here; ./ci-local.sh checks them.
set -uo pipefail

# Reads the hook input from stdin into $input
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

cwd=$(slashes "$(json_field cwd)")
[ -n "$cwd" ] || cwd=$PWD
root=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null) || exit 0
cd "$root" || exit 0

changed=$(git status --porcelain --untracked-files=all -- backend frontend | cut -c4- | sed 's/.* -> //')

# fingerprint <paths>: one hash of the paths and their current contents
fingerprint() {
  local path
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    printf '%s %s\n' "$path" "$( [ -f "$path" ] && git hash-object -- "$path")"
  done <<<"$1" | git hash-object --stdin
}

failed=

# check <side> <paths> <command...>: runs the check unless these changes
# already passed it
check() {
  local side=$1 paths=$2 out sum stamp
  shift 2
  [ -n "$paths" ] || return 0
  stamp=$(git rev-parse --path-format=absolute --git-path "claude-typecheck-$side")
  sum=$(fingerprint "$paths")
  if [ -f "$stamp" ] && [ "$(cat "$stamp")" = "$sum" ]; then
    return 0
  fi
  if out=$("$@" 2>&1); then
    printf '%s\n' "$sum" >"$stamp"
  else
    rm -f "$stamp"
    failed+="$side type check failed:"$'\n'"$(printf '%s\n' "$out" | tail -n 40)"$'\n'
  fi
}

# TYPECHECK_SIDES limits the sides (check_claude_hooks.sh checks one at a time)
sides=" ${TYPECHECK_SIDES:-backend frontend} "

backend_paths=$(printf '%s\n' "$changed" | grep -E '^backend/.*\.py$' || true)
if [[ $sides == *" backend "* ]] && mypy=$(backend_tool "$root" mypy); then
  check backend "$backend_paths" sh -c 'cd backend && exec "$0"' "$mypy"
fi

frontend_paths=$(printf '%s\n' "$changed" |
  grep -E '^frontend/(.*\.tsx?|tsconfig[^/]*\.json|package\.json)$' || true)
if [[ $sides == *" frontend "* ]] && [ -d frontend/node_modules ]; then
  check frontend "$frontend_paths" sh -c 'cd frontend && exec npm run --silent typecheck'
fi

[ -n "$failed" ] || exit 0
printf '%s' "$failed" >&2
if [ "$(json_field stop_hook_active)" = true ]; then
  echo '(Already sent back once this turn: reported only. .claude/hooks/typecheck-on-stop.sh)' >&2
  exit 0
fi
echo 'Fix these before ending the turn (.claude/hooks/typecheck-on-stop.sh).' >&2
exit 2
