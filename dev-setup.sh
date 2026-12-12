#!/usr/bin/env bash
# Sets up a fresh clone or worktree to run the app and its checks: creates
# backend/.venv if it is missing and installs the backend's locked
# requirements into it, then installs the frontend's packages from its lock
# file. Safe to run again: it brings both up to date with the locks.
#
#   ./dev-setup.sh
set -euo pipefail

cd "$(dirname "$0")"

if [ ! -d backend/.venv ]; then
  echo "Creating backend/.venv"
  python -m venv backend/.venv
fi
if [ -f backend/.venv/Scripts/activate ]; then
  # shellcheck disable=SC1091
  . backend/.venv/Scripts/activate
else
  # shellcheck disable=SC1091
  . backend/.venv/bin/activate
fi
echo "Installing the backend's requirements"
python -m pip install --quiet --disable-pip-version-check -r backend/requirements-dev.txt

echo "Installing the frontend's packages"
(cd frontend && npm ci --no-audit --no-fund)

echo
echo "Python $(python -c 'import platform; print(platform.python_version())'), Node $(node --version)"
echo "The images use: $(sed -n 's/^FROM \(python:[^ -]*\).*/\1/p' backend/Dockerfile | head -n 1)," \
  "$(sed -n 's/^FROM \(node:[^ -]*\).*/\1/p' nginx/Dockerfile | head -n 1)"
if [ ! -f nginx/certs/fullchain.pem ]; then
  echo "nginx/certs/ has no certificate: E2E needs one (README gives the openssl command)"
fi
