#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT_PATH="$ROOT_DIR/tool/set_console_claims.cjs"

for arg in "$@"; do
  if [[ "$arg" == "--help" || "$arg" == "-h" ]]; then
    node "$SCRIPT_PATH" --help
    exit 0
  fi
done

if ! command -v gcloud >/dev/null 2>&1; then
  if [[ -n "${GOOGLE_APPLICATION_CREDENTIALS:-}" ]] && [[ -f "${GOOGLE_APPLICATION_CREDENTIALS}" ]]; then
    :
  else
    echo "gcloud is required unless GOOGLE_APPLICATION_CREDENTIALS points to a service-account JSON file." >&2
    exit 1
  fi
elif [[ -n "${GOOGLE_APPLICATION_CREDENTIALS:-}" ]] && [[ -f "${GOOGLE_APPLICATION_CREDENTIALS}" ]]; then
  :
elif ! gcloud auth application-default print-access-token >/dev/null 2>&1; then
  cat >&2 <<'EOF'
Application Default Credentials are not configured.
Run:
  gcloud auth application-default login

Or point GOOGLE_APPLICATION_CREDENTIALS at a service-account JSON file, then rerun this helper.
EOF
  exit 1
fi

TEMP_DIR="$(mktemp -d)"
cleanup() {
  rm -rf "$TEMP_DIR"
}
trap cleanup EXIT

pushd "$TEMP_DIR" >/dev/null
npm init -y >/dev/null 2>&1
npm install --silent firebase-admin >/dev/null
NODE_PATH="$TEMP_DIR/node_modules" node "$SCRIPT_PATH" "$@"
popd >/dev/null
