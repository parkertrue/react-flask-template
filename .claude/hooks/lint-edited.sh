#!/usr/bin/env bash
# PostToolUse hook for Edit and Write: lints the file just written with the
# repository's own config, auto-fixing what the linter can fix, and reports
# what is left to Claude (exit 2) so it is fixed while the file is in hand.
#   - Python under backend/ or .github/scripts/: ruff check --fix, run from
#     backend/ as CI runs it (each tree has its own ruff.toml)
#   - TypeScript and JavaScript under frontend/: eslint --fix
# Any other file, a deleted one, or a checkout whose tools are not
# installed yet (./dev-setup.sh) passes silently. A fix rewrites the file,
# so Claude reads it again before its next edit there.
set -uo pipefail

# Reads the hook input from stdin into $input
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

file=$(slashes "$(json_field tool_input.file_path)")
[ -f "$file" ] || exit 0
dir=$(dirname "$file")
root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || exit 0
# The path from the repository root, read from git so that the drive's case
# (c: or C:) cannot get in the way
rel="$(git -C "$dir" rev-parse --show-prefix)$(basename "$file")"

report() {
  {
    echo "Lint findings left in $rel after auto-fixing (.claude/hooks/lint-edited.sh):"
    printf '%s\n' "$1" | head -n 40
  } >&2
  exit 2
}

case "$rel" in
  backend/*.py | .github/scripts/*.py)
    ruff=$(backend_tool "$root" ruff) || exit 0
    if ! out=$(cd "$root/backend" && "$ruff" check --fix --force-exclude --quiet "$file" 2>&1); then
      report "$out"
    fi
    ;;
  frontend/*.ts | frontend/*.tsx | frontend/*.js | frontend/*.mjs | frontend/*.cjs)
    case "$rel" in frontend/node_modules/*) exit 0 ;; esac
    eslint=$root/frontend/node_modules/.bin/eslint
    [ -x "$eslint" ] || exit 0
    if ! out=$(cd "$root/frontend" && "$eslint" --fix --no-warn-ignored --max-warnings 0 "$file" 2>&1); then
      report "$out"
    fi
    ;;
esac
exit 0
