#!/usr/bin/env bash
# Runs what GitHub's CI runs, on this machine: lint, type checks, both unit
# suites, the Scaffold job, the static checks (compose, workflows, shell,
# Dockerfiles, nginx, whitespace), the integration suite and Playwright E2E.
# Batch changes on a branch, pass this, then push one PR for GitHub to run
# once. It checks the working tree as it is, uncommitted changes included.
#
#   ./ci-local.sh           everything above
#   ./ci-local.sh --quick   no Docker stacks: lint, types, unit, Scaffold,
#                           static checks
#   ./ci-local.sh --smoke   also the Platform and Deploy smoke jobs (ports 80
#                           and 443 free; about 10 minutes more)
#
# Each step's output is kept short; a failing step's last lines are printed,
# and every step's full log stays in the directory named at the start.
# It ends with a summary and exits non-zero when any step failed.
set -uo pipefail

cd "$(dirname "$0")" || exit 1
ROOT=$PWD
QUICK=false
SMOKE=false
for arg in "$@"; do
  case "$arg" in
    --quick) QUICK=true ;;
    --smoke) SMOKE=true ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

LOG_DIR=$(mktemp -d)
PASSED=()
FAILED=()

# Run one named step in a subshell, from the repository root
step() {
  local name=$1
  shift
  local log
  log="$LOG_DIR/$(echo "$name" | tr -c 'A-Za-z0-9' '_').log"
  printf '%-34s' "$name"
  local started=$SECONDS
  if (cd "$ROOT" && "$@") >"$log" 2>&1; then
    printf 'pass  (%ss)\n' $((SECONDS - started))
    PASSED+=("$name")
  else
    printf 'FAIL  (%ss)\n' $((SECONDS - started))
    FAILED+=("$name")
    sed 's/^/    /' "$log" | tail -n 60
  fi
}

venv() {
  if [ -f "$ROOT/backend/.venv/Scripts/activate" ]; then
    # shellcheck disable=SC1091
    . "$ROOT/backend/.venv/Scripts/activate"
  else
    # shellcheck disable=SC1091
    . "$ROOT/backend/.venv/bin/activate"
  fi
}

# A Python tool CI runs with pipx; without pipx, in a throwaway container
pip_tool() {
  local spec=$1
  shift
  if command -v pipx >/dev/null; then
    pipx run --spec "$spec" "$@"
  else
    MSYS_NO_PATHCONV=1 docker run --rm -v "$(pwd -W 2>/dev/null || pwd):/mnt" -w /mnt python:3.15-slim \
      sh -c 'pip install --quiet --root-user-action=ignore "$0" && exec "$@"' "$spec" "$@"
  fi
}

backend_lint() { venv && cd backend && ruff check . && ruff check ../.github/scripts; }
backend_types() { venv && cd backend && mypy; }
lint_rules() { venv && cd backend && python ../.github/scripts/check_lint_rules.py; }
backend_unit() { venv && cd backend && ./run_tests.sh unit; }
frontend_lint() { cd frontend && npm run lint; }
frontend_types() { cd frontend && npm run typecheck; }
claude_hooks() { bash .github/scripts/check_claude_hooks.sh; }
frontend_unit() { cd frontend && npm run test:coverage; }

# CI's Scaffold job, on a copy of the working tree: remove_examples.py
# deletes the examples wherever it runs
scaffold() {
  local copy status
  copy=$(mktemp -d)
  git ls-files -z --cached --others --exclude-standard |
    while IFS= read -r -d '' file; do [ -e "$file" ] && printf '%s\0' "$file"; done |
    tar --null -T - -cf - | tar -xf - -C "$copy" || return 1
  (
    venv && cd "$copy" &&
      python .github/scripts/remove_examples.py &&
      (cd frontend && npm ci --no-audit --no-fund) &&
      python backend/export_schemas.py &&
      (cd frontend && npm run api-types) &&
      (cd backend && ruff check . && mypy && ./run_tests.sh unit) &&
      (cd frontend && npm run lint && npm run typecheck && npm run test:coverage)
  )
  status=$?
  rm -rf "$copy"
  return $status
}

compose_files() {
  docker compose --env-file .env.dev -f docker-compose.dev.yml config --quiet &&
    docker compose --env-file .env.test -f docker-compose.test.yml --profile e2e config --quiet &&
    docker compose --env-file .env.prod.example config --quiet &&
    venv && python .github/scripts/check_compose.py && python .github/scripts/check_db_init.py
}

workflow_checks() {
  venv &&
    test -s LICENSE &&
    python .github/scripts/check_required_checks.py &&
    python .github/scripts/check_versions.py &&
    python .github/scripts/check_build_pull.py &&
    python .github/scripts/check_skill_frontmatter.py &&
    python .github/scripts/check_decision_refs.py &&
    python .github/scripts/check_claude_files.py &&
    pip_tool zizmor==1.30.1 zizmor .
}

# The same pinned images CI uses (ci.yml)
shell_scripts() {
  # shellcheck disable=SC2046
  MSYS_NO_PATHCONV=1 docker run --rm -v "$(pwd -W 2>/dev/null || pwd):/mnt" -w /mnt \
    koalaman/shellcheck:v0.11.0@sha256:61862eba1fcf09a484ebcc6feea46f1782532571a34ed51fedf90dd25f925a8d \
    -S warning $(git ls-files '*.sh')
}

dockerfiles() {
  for file in backend/Dockerfile nginx/Dockerfile; do
    echo "$file"
    docker run --rm -i \
      hadolint/hadolint:v2.15.1@sha256:32dac94127fd60b7b7e3fbfc65e1383b9b5e25c9bfd7b8536de7a539fe68a12d <"$file" || return 1
  done
}

# CI's Nginx config job: render both modes, then gixy on what was rendered
nginx_config() {
  local out mode
  # gixy's container sees the repository at /mnt, so render inside it, in
  # the gitignored temp/
  mkdir -p temp && out=$(mktemp -d -p temp) || return 1
  bash .github/scripts/check_nginx.sh "$out" || { rm -rf "$out"; return 1; }
  for mode in tls behind-proxy; do
    pip_tool gixy-ng==0.2.55 gixy --skips hsts_header,try_files_is_evil_too \
      "$out/nginx-$mode.conf" || { rm -rf "$out"; return 1; }
  done
  rm -rf "$out"
}

whitespace() {
  local status=0
  if git grep -nI '[[:blank:]]$' -- ':!*.md'; then
    echo 'Trailing whitespace on the lines above'
    status=1
  fi
  while IFS= read -r -d '' file; do
    if [ -s "$file" ] && grep -Iq . "$file" && [ -n "$(tail -c1 "$file")" ]; then
      echo "No newline at end of file: $file"
      status=1
    fi
  done < <(git ls-files -z)
  return $status
}

TEST_STACK=(docker compose --env-file .env.test -f docker-compose.test.yml)

# A stack left up from an earlier run would run older code, and the E2E
# stack shares the test database: start clean
e2e_down() { "${TEST_STACK[@]}" --profile e2e down -v; }
backend_integration() { e2e_down && venv && cd backend && ./run_tests.sh integration; }

# Playwright brings the e2e profile up itself; then, as CI does, every line
# the backend image wrote must be JSON
playwright() {
  local status service
  e2e_down || return 1
  (cd frontend && npm run test:e2e)
  status=$?
  if [ $status -eq 0 ]; then
    venv || status=1
    for service in migrate backend worker; do
      "${TEST_STACK[@]}" --profile e2e logs --no-log-prefix --no-color "$service" |
        python .github/scripts/check_json_logs.py || status=1
    done
  fi
  e2e_down
  return $status
}

PLATFORM_STACK=("${TEST_STACK[@]}" -f .github/smoke/platform.yml --profile platform)
platform_smoke() {
  local status
  e2e_down || return 1
  "${PLATFORM_STACK[@]}" up -d --build --wait &&
    venv && python .github/scripts/smoke_platform.py
  status=$?
  "${PLATFORM_STACK[@]}" --profile e2e down -v
  return $status
}

# Its build logs are not all cp1252, which Windows' Python prints by default
deploy_smoke() { venv && PYTHONIOENCODING=utf-8 python -B .github/scripts/smoke_deploy.py; }

echo "Logs: $LOG_DIR"
step 'Backend lint' backend_lint
step 'Backend types' backend_types
step 'Lint rules (planted cases)' lint_rules
step 'Backend unit' backend_unit
step 'Frontend lint' frontend_lint
step 'Frontend types' frontend_types
step 'Frontend unit' frontend_unit
step 'Claude hooks (planted cases)' claude_hooks
step 'Scaffold' scaffold
step 'Compose files' compose_files
step 'Workflows' workflow_checks
step 'Shell scripts' shell_scripts
step 'Dockerfiles' dockerfiles
step 'Nginx config' nginx_config
step 'Whitespace' whitespace
if [ "$QUICK" = false ]; then
  step 'Backend integration' backend_integration
  step 'Playwright E2E' playwright
fi
if [ "$SMOKE" = true ]; then
  step 'Platform smoke' platform_smoke
  step 'Deploy smoke' deploy_smoke
fi

echo
echo "${#PASSED[@]} passed, ${#FAILED[@]} failed"
for name in "${FAILED[@]}"; do echo "  failed: $name"; done
[ "${#FAILED[@]}" -eq 0 ]
