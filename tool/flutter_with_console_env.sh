#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="${ROOT_DIR}/.env"

if [[ ! -f "${ENV_FILE}" ]]; then
  echo "Missing .env at ${ENV_FILE}" >&2
  exit 1
fi

set -a
source "${ENV_FILE}"
set +a

required_vars=(
  FB_API_KEY
  FB_APP_ID
  FB_MESSAGING_SENDER_ID
  FB_PROJECT_ID
)

for var_name in "${required_vars[@]}"; do
  if [[ -z "${!var_name:-}" ]]; then
    echo "Missing required ${var_name} in .env" >&2
    exit 1
  fi
done

flutter "$@" \
  --dart-define=ARM_CONSOLE_FIREBASE_API_KEY="${FB_API_KEY}" \
  --dart-define=ARM_CONSOLE_FIREBASE_APP_ID="${FB_APP_ID}" \
  --dart-define=ARM_CONSOLE_FIREBASE_MESSAGING_SENDER_ID="${FB_MESSAGING_SENDER_ID}" \
  --dart-define=ARM_CONSOLE_FIREBASE_PROJECT_ID="${FB_PROJECT_ID}" \
  --dart-define=ARM_CONSOLE_FIREBASE_AUTH_DOMAIN="${FB_AUTH_DOMAIN:-}" \
  --dart-define=ARM_CONSOLE_FIREBASE_STORAGE_BUCKET="${FB_STORAGE_BUCKET:-}" \
  --dart-define=ARM_CONSOLE_FIREBASE_MEASUREMENT_ID="${FB_MEASUREMENT_ID:-}" \
  --dart-define=ARM_CONSOLE_FIREBASE_DATABASE_URL="${FB_DATABASE_URL:-}" \
  --dart-define=ARM_CONSOLE_FIREBASE_ANDROID_CLIENT_ID="${FB_ANDROID_CLIENT_ID:-}" \
  --dart-define=ARM_CONSOLE_FIREBASE_IOS_CLIENT_ID="${FB_IOS_CLIENT_ID:-}" \
  --dart-define=ARM_CONSOLE_FIREBASE_IOS_BUNDLE_ID="${FB_IOS_BUNDLE_ID:-}"
