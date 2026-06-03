#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

bash tool/flutter_with_console_env.sh build web --release
npx -y firebase-tools@latest deploy --only hosting "$@"
