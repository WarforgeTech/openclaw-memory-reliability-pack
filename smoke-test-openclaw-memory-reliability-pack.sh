#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
INSTALLER="${SCRIPT_DIR}/install-openclaw-memory-reliability-pack.sh"
VERIFY="${SCRIPT_DIR}/verify-openclaw-memory-reliability-pack.sh"
# shellcheck source=./openclaw-memory-pack-common.sh
source "${SCRIPT_DIR}/openclaw-memory-pack-common.sh"

PROFILE="mempack-smoke"

usage() {
  cat <<'EOF'
Usage:
  smoke-test-openclaw-memory-reliability-pack.sh [--profile NAME]

Prepares a fresh profile workspace with the memory reliability pack and prints
the next commands to complete onboarding, auth, install verification, and rollback.
EOF
}

while (($# > 0)); do
  case "$1" in
    --profile)
      PROFILE="${2:-}"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

workspace_info="$(resolve_workspace_info "${PROFILE}" "")"
WORKSPACE="$(printf '%s' "${workspace_info}" | sed -n '2p')"

bash "${INSTALLER}" --profile "${PROFILE}"

cat <<EOF

Smoke profile prepared

Profile: ${PROFILE}
Workspace: ${WORKSPACE}

Next commands:

1. Onboard the fresh profile if it does not exist yet:
   openclaw --profile ${PROFILE} onboard --install-daemon

2. Verify auth/model access:
   openclaw --profile ${PROFILE} models status --status-plain

3. Run the packaged verifier:
   bash ${VERIFY} --profile ${PROFILE}

4. Roll back the pack if you want a clean smoke workspace again:
   bash ${SCRIPT_DIR}/uninstall-openclaw-memory-reliability-pack.sh --profile ${PROFILE}
EOF
