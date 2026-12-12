#!/usr/bin/env bash
# Sourced by lint-edited.sh and typecheck-on-stop.sh: reads the hook input
# Claude Code sends on stdin.
input=$(cat)

# json_field <dotted.key>: that field of the hook input held in $input, or
# nothing. Node reads it, since the frontend needs Node anyway and jq is not
# everywhere (Windows' Git Bash lacks it).
json_field() {
  printf '%s' "$input" | node -e '
    let s = "";
    process.stdin.on("data", (d) => (s += d)).on("end", () => {
      let v;
      try { v = JSON.parse(s); } catch { return; }
      for (const k of process.argv[1].split(".")) v = v == null ? undefined : v[k];
      if (v != null) process.stdout.write(String(v));
    });' "$1"
}

# slashes <path>: the path with forward slashes, as git and bash take it on
# every platform
slashes() {
  printf '%s' "${1//\\//}"
}

# backend_tool <root> <name>: the backend venv's copy of a tool (ruff,
# mypy), else the one on PATH (CI installs into its own Python); fails when
# there is neither
backend_tool() {
  local venv=$1/backend/.venv
  if [ -x "$venv/Scripts/$2.exe" ]; then
    printf '%s' "$venv/Scripts/$2.exe"
  elif [ -x "$venv/bin/$2" ]; then
    printf '%s' "$venv/bin/$2"
  else
    command -v "$2"
  fi
}
