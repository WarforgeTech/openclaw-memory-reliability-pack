#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="${SCRIPT_DIR}"

PROJECT=""
SERVICE=""
ENVIRONMENT=""
PROFILE=""
WORKSPACE=""
BUNDLE_PATH=""

usage() {
  cat <<'EOF'
Usage:
  railway-gate-openclaw-memory-reliability-pack.sh \
    --project PROJECT \
    --service SERVICE \
    [--environment ENVIRONMENT] \
    [--profile NAME] \
    [--workspace PATH] \
    [--bundle PATH]

Runs the packaged memory-pack release gate on a Railway service by:
  1. uploading the latest bundle
  2. running install --dry-run
  3. running install
  4. running verify
  5. running the debug collector

Examples:
  bash railway-gate-openclaw-memory-reliability-pack.sh \
    --project my-project \
    --service openclaw \
    --environment production

  bash railway-gate-openclaw-memory-reliability-pack.sh \
    --project my-project \
    --service openclaw \
    --workspace /data/workspace
EOF
}

while (($# > 0)); do
  case "$1" in
    --project)
      PROJECT="${2:-}"
      shift 2
      ;;
    --service)
      SERVICE="${2:-}"
      shift 2
      ;;
    --environment)
      ENVIRONMENT="${2:-}"
      shift 2
      ;;
    --profile)
      PROFILE="${2:-}"
      shift 2
      ;;
    --workspace)
      WORKSPACE="${2:-}"
      shift 2
      ;;
    --bundle)
      BUNDLE_PATH="${2:-}"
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

if [[ -z "${PROJECT}" || -z "${SERVICE}" ]]; then
  echo "--project and --service are required." >&2
  usage >&2
  exit 1
fi

if ! command -v railway >/dev/null 2>&1; then
  echo "railway CLI not found." >&2
  exit 1
fi

if ! railway whoami >/dev/null 2>&1; then
  echo "Railway CLI is not authenticated. Run: railway login --browserless" >&2
  exit 1
fi

if [[ -z "${BUNDLE_PATH}" ]]; then
  BUNDLE_PATH="$(find "${ROOT_DIR}/.artifacts/client-bundles" -maxdepth 1 -type f -name 'openclaw-memory-reliability-pack-*.zip' | sort | tail -n 1)"
fi

if [[ -z "${BUNDLE_PATH}" || ! -f "${BUNDLE_PATH}" ]]; then
  echo "Bundle zip not found. Building one now..." >&2
  bash "${ROOT_DIR}/build-openclaw-memory-client-package.sh" >/tmp/openclaw-memory-pack-build.txt
  BUNDLE_PATH="$(awk '/\.zip$/{print; exit}' /tmp/openclaw-memory-pack-build.txt)"
fi

if [[ -z "${BUNDLE_PATH}" || ! -f "${BUNDLE_PATH}" ]]; then
  echo "Bundle zip not found after build." >&2
  exit 1
fi

RAILWAY_ARGS=(--project "${PROJECT}" --service "${SERVICE}")
if [[ -n "${ENVIRONMENT}" ]]; then
  RAILWAY_ARGS+=(--environment "${ENVIRONMENT}")
fi

railway_ssh() {
  railway ssh "${RAILWAY_ARGS[@]}" "$@"
}

TMP_DIR="$(mktemp -d)"
cleanup() {
  rm -rf "${TMP_DIR}"
}
trap cleanup EXIT

UNZIP_DIR="${TMP_DIR}/bundle"
TARBALL="${TMP_DIR}/memory-pack.tar.gz"
mkdir -p "${UNZIP_DIR}"
unzip -q "${BUNDLE_PATH}" -d "${UNZIP_DIR}"
tar -C "${UNZIP_DIR}" -czf "${TARBALL}" .

REMOTE_TMP="/tmp/openclaw-memory-pack-$$"
REMOTE_TAR="${REMOTE_TMP}.tar.gz"
REMOTE_DIR="${REMOTE_TMP}-dir"
REMOTE_B64="${REMOTE_TMP}.b64"

INSTALL_ARGS=()
if [[ -n "${PROFILE}" ]]; then
  INSTALL_ARGS+=(--profile "${PROFILE}")
fi
if [[ -n "${WORKSPACE}" ]]; then
  INSTALL_ARGS+=(--workspace "${WORKSPACE}")
fi

INSTALL_ARGS_SHELL=""
if ((${#INSTALL_ARGS[@]} > 0)); then
  printf -v INSTALL_ARGS_SHELL ' %q' "${INSTALL_ARGS[@]}"
fi

echo "Target: project=${PROJECT} service=${SERVICE} environment=${ENVIRONMENT:-"(linked/default)"}"
echo "Bundle: ${BUNDLE_PATH}"

railway_ssh sh -lc "mkdir -p /tmp && rm -f ${REMOTE_B64} ${REMOTE_TAR} && rm -rf ${REMOTE_DIR}"
base64 < "${TARBALL}" | fold -w 2000 | while IFS= read -r chunk; do
  railway_ssh sh -lc "printf '%s' '${chunk}' >> ${REMOTE_B64}"
done

railway_ssh sh -lc "base64 -d < ${REMOTE_B64} > ${REMOTE_TAR} && mkdir -p ${REMOTE_DIR} && tar -xzf ${REMOTE_TAR} -C ${REMOTE_DIR}"
railway_ssh sh -lc "echo OPENCLAW_WORKSPACE_DIR=\${OPENCLAW_WORKSPACE_DIR:-}; echo CLAWDBOT_WORKSPACE_DIR=\${CLAWDBOT_WORKSPACE_DIR:-}; openclaw config get agents.defaults.workspace || true"
railway_ssh sh -lc "cd ${REMOTE_DIR}/* && bash install-openclaw-memory-reliability-pack.sh --dry-run${INSTALL_ARGS_SHELL}"
railway_ssh sh -lc "cd ${REMOTE_DIR}/* && bash install-openclaw-memory-reliability-pack.sh${INSTALL_ARGS_SHELL}"
railway_ssh sh -lc "cd ${REMOTE_DIR}/* && bash verify-openclaw-memory-reliability-pack.sh${INSTALL_ARGS_SHELL}"
railway_ssh sh -lc "cd ${REMOTE_DIR}/* && bash collect-openclaw-memory-pack-debug.sh${INSTALL_ARGS_SHELL}"

echo "Railway memory-pack gate passed for project ${PROJECT} service ${SERVICE}"
