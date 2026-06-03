#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(pwd)"

ENV_FILE=".env"
DART_FILE=""

while (($# > 0)); do
  case "$1" in
    --env-file)
      ENV_FILE="${2:-}"
      shift 2
      ;;
    --dart-file)
      DART_FILE="${2:-}"
      shift 2
      ;;
    --help|-h)
      cat <<'EOF'
Usage: bash tool/check_arm_firebase_config.sh [--env-file PATH] [--dart-file PATH]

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

Source order:
  - a Dart options file if present (`options.dart`, `firebase_options.dart`, or `lib/firebase_options.dart`)
  - the env file passed with `--env-file` or `.env` in the current directory
EOF
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 1
      ;;
  esac
done

if [[ -z "${DART_FILE}" ]]; then
  for candidate in \
    "options.dart" \
    "firebase_options.dart" \
    "lib/firebase_options.dart" \
    "lib/options.dart"; do
    if [[ -f "${candidate}" ]]; then
      DART_FILE="${candidate}"
      break
    fi
  done
fi

if [[ -n "${ENV_FILE}" && -f "${ENV_FILE}" ]]; then
  set -a
  # shellcheck disable=SC1090
  source "${ENV_FILE}"
  set +a
fi

get_value() {
  local key="$1"
  local value=""

  if [[ -n "${DART_FILE}" && -f "${DART_FILE}" ]]; then
    value="$(get_dart_value "${DART_FILE}" "${key}")"
  fi

  if [[ -z "${value}" ]]; then
    value="${!key:-}"
  fi

  printf '%s' "${value}"
}

get_dart_value() {
  local file="$1"
  local key="$2"
  local candidate
  local value

  for candidate in $(dart_keys_for "${key}"); do
    value="$(extract_dart_value "${file}" "${candidate}")"
    if [[ -n "${value}" ]]; then
      printf '%s' "${value}"
      return 0
    fi
  done

  printf '%s' ''
}

dart_keys_for() {
  case "$1" in
    FB_API_KEY) printf '%s\n' "FB_API_KEY" "apiKey" ;;
    FB_APP_ID) printf '%s\n' "FB_APP_ID" "appId" ;;
    FB_MESSAGING_SENDER_ID) printf '%s\n' "FB_MESSAGING_SENDER_ID" "messagingSenderId" ;;
    FB_PROJECT_ID) printf '%s\n' "FB_PROJECT_ID" "projectId" ;;
    FB_AUTH_DOMAIN) printf '%s\n' "FB_AUTH_DOMAIN" "authDomain" ;;
    FB_STORAGE_BUCKET) printf '%s\n' "FB_STORAGE_BUCKET" "storageBucket" ;;
    FB_MEASUREMENT_ID) printf '%s\n' "FB_MEASUREMENT_ID" "measurementId" ;;
    FB_DATABASE_URL) printf '%s\n' "FB_DATABASE_URL" "databaseURL" "databaseUrl" ;;
    FB_ANDROID_CLIENT_ID) printf '%s\n' "FB_ANDROID_CLIENT_ID" "androidClientId" ;;
    FB_IOS_CLIENT_ID) printf '%s\n' "FB_IOS_CLIENT_ID" "iosClientId" ;;
    FB_IOS_BUNDLE_ID) printf '%s\n' "FB_IOS_BUNDLE_ID" "iosBundleId" ;;
    *) printf '%s\n' "$1" ;;
  esac
}

extract_dart_value() {
  local file="$1"
  local key="$2"
  LC_ALL=C LANG=C perl - "$file" "$key" <<'PERL'
use strict;
use warnings;

my ($file, $key) = @ARGV;
open my $fh, '<', $file or exit 0;
local $/;
my $text = <$fh>;

my @patterns = (
  qr/(?<![A-Za-z0-9_])\Q$key\E\s*[:=]\s*(?:const\s+)?['"]([^'"]*)['"]/s,
  qr/(?<![A-Za-z0-9_])['"]\Q$key\E['"]\s*[:=]\s*(?:const\s+)?['"]([^'"]*)['"]/s,
);

for my $pattern (@patterns) {
  if ($text =~ $pattern) {
    print $1;
    exit 0;
  }
}

exit 0;
PERL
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
echo "Directory: ${PROJECT_DIR}"
echo "Env file: ${ENV_FILE}"
if [[ -n "${DART_FILE}" ]]; then
  echo "Dart file: ${DART_FILE}"
else
  echo "Dart file: (none detected)"
fi
echo

if [[ ${#missing_required[@]} -gt 0 ]]; then
  echo "[FAIL] Missing required Firebase config values: ${missing_required[*]}"
  echo "Add them to ${ENV_FILE}, export them in the shell, or provide a Dart options file before rerunning."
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

echo
echo "Compatibility summary:"
echo " - Core Firebase client config is complete."
echo " - ARM web sign-in support is best with FB_AUTH_DOMAIN present."
echo " - ARM screenshot/evidence support is best with FB_STORAGE_BUCKET present."
