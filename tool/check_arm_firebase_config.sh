#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${ROOT_DIR}"

ENV_FILE=".env"
if [[ $# -gt 0 && "${1:-}" == "--env-file" ]]; then
  ENV_FILE="${2:-.env}"
  shift 2
fi

if [[ $# -gt 0 ]]; then
  case "${1:-}" in
    --help|-h)
      cat <<'EOF'
Usage: bash tool/check_arm_firebase_config.sh [--env-file PATH]

Checks whether the current project's Firebase config is compatible with the
ARM requirements.

Required values:
  - FB_API_KEY
  - FB_APP_ID
  - FB_MESSAGING_SENDER_ID
  - FB_PROJECT_ID

Recommended values:
  - FB_AUTH_DOMAIN
  - FB_STORAGE_BUCKET
EOF
      exit 0
      ;;
  esac
fi

if [[ -f "${ENV_FILE}" ]]; then
  set -a
  # shellcheck disable=SC1090
  source "${ENV_FILE}"
  set +a
fi

get_value() {
  local key="$1"
  local value="${!key:-}"
  printf '%s' "${value}"
}

required_vars=(
  FB_API_KEY
  FB_APP_ID
  FB_MESSAGING_SENDER_ID
  FB_PROJECT_ID
)

recommended_vars=(
  FB_AUTH_DOMAIN
  FB_STORAGE_BUCKET
)

missing_required=()
for key in "${required_vars[@]}"; do
  if [[ -z "$(get_value "${key}")" ]]; then
    missing_required+=("${key}")
  fi
done

project_id="$(get_value FB_PROJECT_ID)"
auth_domain="$(get_value FB_AUTH_DOMAIN)"
storage_bucket="$(get_value FB_STORAGE_BUCKET)"

echo "ARM Firebase compatibility check"
echo "Directory: ${ROOT_DIR}"
echo "Env file: ${ENV_FILE}"
echo

if [[ ${#missing_required[@]} -gt 0 ]]; then
  echo "[FAIL] Missing required Firebase config values: ${missing_required[*]}"
  echo "Add them to ${ENV_FILE} or export them in the shell before rerunning."
  exit 1
fi

echo "[PASS] Required Firebase config values are present."
echo "       projectId: ${project_id}"

if [[ ! "${project_id}" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
  echo "[WARN] FB_PROJECT_ID does not look like a slug-style Firebase project id."
fi

if [[ -n "${auth_domain}" ]]; then
  echo "[PASS] FB_AUTH_DOMAIN is set: ${auth_domain}"
else
  echo "[WARN] FB_AUTH_DOMAIN is missing. Web sign-in may be incomplete without it."
fi

if [[ -n "${storage_bucket}" ]]; then
  echo "[PASS] FB_STORAGE_BUCKET is set: ${storage_bucket}"
else
  echo "[WARN] FB_STORAGE_BUCKET is missing. Screenshot/evidence storage support will be limited."
fi

for key in "${recommended_vars[@]}"; do
  value="$(get_value "${key}")"
  if [[ -n "${value}" ]]; then
    echo "[PASS] ${key} is set."
  fi
done

echo
echo "Compatibility summary:"
echo " - Core Firebase client config is complete."
echo " - ARM web sign-in support is best with FB_AUTH_DOMAIN present."
echo " - ARM screenshot/evidence support is best with FB_STORAGE_BUCKET present."
