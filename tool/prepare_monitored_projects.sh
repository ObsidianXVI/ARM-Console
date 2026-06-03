#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
DEFAULT_PROJECTS_FILE="${ROOT_DIR}/projects.json"

REQUIRED_SERVICES=(
  "firestore.googleapis.com|Cloud Firestore|ARM telemetry issues and cases are stored in Firestore."
  "storage.googleapis.com|Cloud Storage|ARM screenshots and other evidence assets are stored in Cloud Storage."
  "identitytoolkit.googleapis.com|Firebase Authentication|Google sign-in and ID tokens depend on Firebase Auth / Identity Toolkit."
)

main() {
  local projects_file="${DEFAULT_PROJECTS_FILE}"
  local project_filter=""

  while (($# > 0)); do
    case "$1" in
      --projects-file)
        projects_file="${2:-}"
        shift 2
        ;;
      --project)
        project_filter+="${project_filter:+$'\n'}${2:-}"
        shift 2
        ;;
      --help|-h)
        print_help
        return 0
        ;;
      *)
        die "Unknown argument: $1"
        ;;
    esac
  done

  require_command gcloud

  local active_account
  active_account="$(gcloud auth list --filter=status:ACTIVE --format='value(account)' 2>/dev/null | head -n1 | tr -d '\r')"
  if [[ -z "${active_account}" ]]; then
    die 'No active gcloud account found. Run `gcloud auth login` or `gcloud auth application-default login` first.'
  fi

  if [[ ! -f "${projects_file}" ]]; then
    die "Projects file not found: ${projects_file}"
  fi

  mapfile -t project_records < <(parse_projects_json "${projects_file}")
  if [[ ${#project_records[@]} -eq 0 ]]; then
    die "No target projects found in ${projects_file}"
  fi

  banner "Preparing ${#project_records[@]} monitored project(s) using ${projects_file}"
  info "Active gcloud account: ${active_account}"
  info "This script checks Firebase-side prerequisites for each monitored project and asks before it enables missing services or creates missing infrastructure."
  info "It does not modify monitored-project app code or console registry data."
  echo

  local record
  for record in "${project_records[@]}"; do
    IFS=$'\t' read -r project_name project_id api_key app_id messaging_sender_id auth_domain storage_bucket <<<"${record}"

    if [[ -n "${project_filter}" ]] && ! project_selected "${project_name}" "${project_id}" "${project_filter}"; then
      continue
    fi

    prepare_project \
      "${project_name}" \
      "${project_id}" \
      "${api_key}" \
      "${app_id}" \
      "${messaging_sender_id}" \
      "${auth_domain}" \
      "${storage_bucket}"
  done
}

prepare_project() {
  local project_name="$1"
  local project_id="$2"
  local api_key="$3"
  local app_id="$4"
  local messaging_sender_id="$5"
  local auth_domain="$6"
  local storage_bucket="$7"

  banner "Project: ${project_name} (${project_id})"
  info "Auth domain: ${auth_domain:-'(not set)'}"
  info "Storage bucket: ${storage_bucket:-'(not set)'}"

  local missing_fields=()
  [[ -n "${project_id}" ]] || missing_fields+=("projectId")
  [[ -n "${api_key}" ]] || missing_fields+=("apiKey")
  [[ -n "${app_id}" ]] || missing_fields+=("appId")
  [[ -n "${messaging_sender_id}" ]] || missing_fields+=("messagingSenderId")

  if [[ ${#missing_fields[@]} -gt 0 ]]; then
    warn "Missing required Firebase config fields: ${missing_fields[*]}"
    warn "Add these values to the project entry before rerunning this script."
    echo
    return 0
  fi

  ok "Required Firebase client config fields are present."

  local service service_label service_reason service_enabled
  for service_entry in "${REQUIRED_SERVICES[@]}"; do
    IFS='|' read -r service service_label service_reason <<<"${service_entry}"
    if service_enabled="$(service_is_enabled "${project_id}" "${service}")"; then
      ok "${service_label}: ${service} is enabled."
    else
      missing "${service_label}: ${service} is not enabled."
      info "${service_reason}"
      if ask_yes_no "Enable ${service_label} for ${project_id} now?"; then
        run_gcloud \
          services enable "${service}" \
          --project "${project_id}" \
          --quiet
        ok "${service_label} enabled."
      else
        warn "${service_label} left disabled."
      fi
    fi
  done

  if firestore_database_exists "${project_id}"; then
    ok "Firestore database exists."
  else
    missing "Firestore database not found."
    if ask_yes_no "Create a native Firestore database for ${project_id} now?"; then
      local location
      location="$(ask_text 'Firestore location to use (for example nam5 or us-central1):')"
      if [[ -z "${location}" ]]; then
        warn "No location provided, so the database was not created."
      else
        run_gcloud \
          firestore databases create \
          --project "${project_id}" \
          --location "${location}"
        ok "Firestore database created."
      fi
    else
      warn "Firestore database creation was declined."
    fi
  fi

  if [[ -n "${storage_bucket}" ]]; then
    if storage_bucket_exists "${project_id}" "${storage_bucket}"; then
      ok "Storage bucket exists and is reachable."
    else
      missing "Storage bucket not found or not reachable: gs://${storage_bucket}"
      if ask_yes_no "Create bucket gs://${storage_bucket} now?"; then
        local location
        location="$(ask_text 'Cloud Storage location to use (for example us or us-central1):')"
        if [[ -z "${location}" ]]; then
          warn "No location provided, so the bucket was not created."
        else
          run_gcloud \
            storage buckets create "gs://${storage_bucket}" \
            --project "${project_id}" \
            --location "${location}" \
            --uniform-bucket-level-access \
            --public-access-prevention
          ok "Storage bucket created."
        fi
      else
        warn "Storage bucket creation was declined."
      fi
    fi
  else
    warn "No storage bucket is configured, so screenshot/evidence asset reads cannot be validated yet."
  fi

  echo
  info "Summary of actions for this project:"
  info " - Verified the Firebase client config needed by the monitored app."
  info " - Checked required Firebase/Google Cloud services."
  info " - Ensured Firestore exists, or offered to create it."
  info " - Checked the configured Storage bucket, or offered to create it."
  info " - Left app-specific telemetry rules and instrumentation untouched."
  echo
}

parse_projects_json() {
  awk '
    function die(message) {
      print message > "/dev/stderr"
      exit 1
    }

    function peek() {
      return substr(text, index, 1)
    }

    function skip_ws() {
      while (index <= length(text) && peek() ~ /[[:space:]]/) {
        index++
      }
    }

    function expect(expected) {
      if (peek() != expected) {
        die("Expected " expected " at position " index)
      }
      index++
    }

    function parse_string(    result, ch, escaped) {
      expect("\"")
      result = ""
      escaped = 0
      while (index <= length(text)) {
        ch = substr(text, index, 1)
        index++
        if (escaped) {
          if (ch == "n") {
            result = result "\n"
          } else if (ch == "t") {
            result = result "\t"
          } else if (ch == "r") {
            result = result "\r"
          } else if (ch == "b") {
            result = result "\b"
          } else if (ch == "f") {
            result = result "\f"
          } else {
            result = result ch
          }
          escaped = 0
          continue
        }
        if (ch == "\\") {
          escaped = 1
          continue
        }
        if (ch == "\"") {
          return result
        }
        result = result ch
      }
      die("Unterminated string")
    }

    function parse_value(    value) {
      if (peek() == "\"") {
        return parse_string()
      }
      if (substr(text, index, 4) == "null") {
        index += 4
        return ""
      }
      die("Unsupported JSON value at position " index)
    }

    BEGIN {
      text = ""
      index = 1
    }

    {
      text = text $0
    }

    END {
      skip_ws()
      expect("{")
      skip_ws()
      if (peek() == "}") {
        exit
      }

      while (index <= length(text)) {
        project_name = parse_string()
        skip_ws()
        expect(":")
        skip_ws()
        expect("{")
        skip_ws()
        delete fields

        while (index <= length(text)) {
          if (peek() == "}") {
            index++
            break
          }

          key = parse_string()
          skip_ws()
          expect(":")
          skip_ws()
          fields[key] = parse_value()
          skip_ws()

          if (peek() == ",") {
            index++
            skip_ws()
            continue
          }

          if (peek() == "}") {
            index++
            break
          }

          die("Expected , or } inside project config at position " index)
        }

        print project_name "\t" fields["projectId"] "\t" fields["apiKey"] "\t" fields["appId"] "\t" fields["messagingSenderId"] "\t" fields["authDomain"] "\t" fields["storageBucket"]
        skip_ws()

        if (peek() == ",") {
          index++
          skip_ws()
          continue
        }

        if (peek() == "}") {
          break
        }

        die("Expected , or } after project object at position " index)
      }
    }
  ' "$1"
}

project_selected() {
  local project_name="$1"
  local project_id="$2"
  local filter_blob="$3"
  local match
  while IFS= read -r match; do
    [[ -z "${match}" ]] && continue
    if [[ "${project_name}" == "${match}" || "${project_id}" == "${match}" ]]; then
      return 0
    fi
  done <<<"${filter_blob}"
  return 1
}

service_is_enabled() {
  local project_id="$1"
  local service="$2"
  local output
  output="$(gcloud services list --enabled --project "${project_id}" --format='value(name)' 2>/dev/null || true)"
  grep -Fxq "${service}" <<<"${output}"
}

firestore_database_exists() {
  local project_id="$1"
  gcloud firestore databases describe --project "${project_id}" --format=json >/dev/null 2>&1
}

storage_bucket_exists() {
  local project_id="$1"
  local bucket_name="$2"
  gcloud storage buckets describe "gs://${bucket_name}" --project "${project_id}" --format=json >/dev/null 2>&1
}

run_gcloud() {
  echo "--> gcloud $*"
  gcloud "$@"
}

ask_yes_no() {
  local answer
  while true; do
    read -r -p "$1 [y/N] " answer || true
    case "${answer,,}" in
      y|yes)
        return 0
        ;;
      ""|n|no)
        return 1
        ;;
      *)
        echo "Please answer y or n."
        ;;
    esac
  done
}

ask_text() {
  local answer
  read -r -p "$1 " answer || true
  printf '%s' "${answer}"
}

print_help() {
  cat <<'EOF'
Usage: bash tool/prepare_monitored_projects.sh [--projects-file PATH] [--project NAME_OR_ID]

Examples:
  bash tool/prepare_monitored_projects.sh
  bash tool/prepare_monitored_projects.sh --project "Zeaus Marketing"
EOF
}

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    die "Required command not found: $1"
  fi
}

banner() {
  echo
  echo "============================================================"
  echo "$1"
  echo "============================================================"
}

info() {
  echo "[info] $1"
}

ok() {
  echo "[ok] $1"
}

warn() {
  echo "[warn] $1"
}

missing() {
  echo "[missing] $1"
}

die() {
  echo "$1" >&2
  exit 1
}

main "$@"
