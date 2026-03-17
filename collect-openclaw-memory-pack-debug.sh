#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./openclaw-memory-pack-common.sh
source "${SCRIPT_DIR}/openclaw-memory-pack-common.sh"

PROFILE=""
WORKSPACE=""

usage() {
  cat <<'EOF'
Usage:
  collect-openclaw-memory-pack-debug.sh [--profile NAME] [--workspace PATH]

Collects non-secret diagnostics that help troubleshoot install/verify failures.
EOF
}

while (($# > 0)); do
  case "$1" in
    --profile)
      PROFILE="${2:-}"
      shift 2
      ;;
    --workspace)
      WORKSPACE="${2:-}"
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

workspace_info="$(resolve_workspace_info "${PROFILE}" "${WORKSPACE}")"
WORKSPACE_SOURCE="$(printf '%s' "${workspace_info}" | sed -n '1p')"
WORKSPACE="$(printf '%s' "${workspace_info}" | sed -n '2p')"
STAMP="$(date -u +%Y%m%d-%H%M%S)"
REPORT_DIR="$(report_dir_path "${WORKSPACE}")"
mkdir -p "${REPORT_DIR}"
OUT_PATH="${REPORT_DIR}/debug-${STAMP}.txt"
LATEST_REPORT=""
if [[ -d "${REPORT_DIR}" ]]; then
  LATEST_REPORT="$(find "${REPORT_DIR}" -maxdepth 1 -type f -name 'verify-*.txt' | sort | tail -n 1 || true)"
fi

{
  echo "OpenClaw Memory Reliability Pack debug collector v${MEMORY_PACK_VERSION}"
  echo "Generated: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "Profile: ${PROFILE:-"(default)"}"
  echo "Workspace: ${WORKSPACE}"
  echo "Workspace source: ${WORKSPACE_SOURCE}"
  echo "OPENCLAW_WORKSPACE_DIR: ${OPENCLAW_WORKSPACE_DIR:-"(unset)"}"
  echo "CLAWDBOT_WORKSPACE_DIR: ${CLAWDBOT_WORKSPACE_DIR:-"(unset)"}"
  echo "OpenClaw available: $(has_openclaw && echo yes || echo no)"
  echo

  if has_openclaw; then
    echo "== OpenClaw version =="
    run_openclaw "${PROFILE}" --version 2>&1 || true
    echo

    echo "== Config workspace =="
    run_openclaw "${PROFILE}" config get agents.defaults.workspace 2>&1 || true
    echo

    echo "== Gateway status =="
    run_openclaw "${PROFILE}" gateway status 2>&1 || true
    echo

    echo "== Memory status =="
    run_openclaw "${PROFILE}" memory status --json 2>&1 || true
    echo

    echo "== Hooks =="
    run_openclaw "${PROFILE}" hooks list 2>&1 || true
    echo
  fi

  echo "== Workspace files =="
  for file_name in AGENTS.md PROJECTS.md TASKS.md MEMORY.md; do
    file_path="${WORKSPACE}/${file_name}"
    echo "-- ${file_name} --"
    if [[ -f "${file_path}" ]]; then
      wc -c "${file_path}" 2>/dev/null || true
      sed -n '1,160p' "${file_path}" 2>/dev/null || true
    else
      echo "(missing)"
    fi
    echo
  done

  echo "== Memory directory =="
  if [[ -d "${WORKSPACE}/memory" ]]; then
    find "${WORKSPACE}/memory" -maxdepth 1 -type f | sort
  else
    echo "(missing)"
  fi
  echo

  echo "== Latest verify report =="
  if [[ -n "${LATEST_REPORT}" && -f "${LATEST_REPORT}" ]]; then
    echo "Path: ${LATEST_REPORT}"
    sed -n '1,220p' "${LATEST_REPORT}"
  else
    echo "(none)"
  fi
} > "${OUT_PATH}"

echo "Wrote debug report: ${OUT_PATH}"
