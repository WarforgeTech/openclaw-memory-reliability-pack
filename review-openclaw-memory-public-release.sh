#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="${SCRIPT_DIR}"
TMP_DIR="$(mktemp -d)"

cleanup() {
  rm -rf "${TMP_DIR}"
}
trap cleanup EXIT

TARGETS=(
  "README.md"
  "HANDOFF.md"
  "OVERVIEW.md"
  "ISSUE-DRAFT.md"
  "build-openclaw-memory-client-package.sh"
  "collect-openclaw-memory-pack-debug.sh"
  "install-openclaw-memory-reliability-pack.sh"
  "openclaw-memory-pack-common.sh"
  "railway-gate-openclaw-memory-reliability-pack.sh"
  "smoke-test-openclaw-memory-reliability-pack.sh"
  "uninstall-openclaw-memory-reliability-pack.sh"
  "verify-openclaw-memory-reliability-pack.sh"
  "memory-reliability-pack"
  ".gitignore"
)

PRIVATE_PATTERNS=(
  "/Users/"
  "railway.com/cli-login"
  "SETUP_PASSWORD="
  "CLAWDBOT_GATEWAY_TOKEN="
  "OPENAI_API_KEY="
  "sk-proj-"
)

echo "Checking for generated artifacts tracked by git..."
if git -C "${ROOT_DIR}" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  TRACKED_GENERATED="$(git -C "${ROOT_DIR}" ls-files | rg '^(\\.artifacts/)' || true)"
  if [[ -n "${TRACKED_GENERATED}" ]]; then
    echo "Tracked generated artifacts found:" >&2
    printf '%s\n' "${TRACKED_GENERATED}" >&2
    exit 1
  fi
else
  echo "Skipping tracked-artifact git check because this folder is not a git repo yet."
fi

echo "Sweeping public files for private identifiers..."
for pattern in "${PRIVATE_PATTERNS[@]}"; do
  MATCHES="$(cd "${ROOT_DIR}" && rg -n --no-heading -F "${pattern}" "${TARGETS[@]}" || true)"
  if [[ -n "${MATCHES}" ]]; then
    echo "Private or environment-specific content found for pattern: ${pattern}" >&2
    printf '%s\n' "${MATCHES}" >&2
    exit 1
  fi
done

echo "Building a fresh release bundle..."
BUILD_OUTPUT="$(bash "${ROOT_DIR}/build-openclaw-memory-client-package.sh")"
printf '%s\n' "${BUILD_OUTPUT}"
ZIP_PATH="$(printf '%s\n' "${BUILD_OUTPUT}" | awk '/\.zip$/{print; exit}')"

if [[ -z "${ZIP_PATH}" || ! -f "${ZIP_PATH}" ]]; then
  echo "Could not locate built zip from build output." >&2
  exit 1
fi

UNZIP_DIR="${TMP_DIR}/bundle"
mkdir -p "${UNZIP_DIR}"
unzip -q "${ZIP_PATH}" -d "${UNZIP_DIR}"

echo "Sweeping built bundle for private identifiers..."
for pattern in "${PRIVATE_PATTERNS[@]}"; do
  MATCHES="$(rg -n --no-heading -F "${pattern}" "${UNZIP_DIR}" || true)"
  if [[ -n "${MATCHES}" ]]; then
    echo "Built bundle still contains private or environment-specific content for pattern: ${pattern}" >&2
    printf '%s\n' "${MATCHES}" >&2
    exit 1
  fi
done

README_PATH="$(find "${UNZIP_DIR}" -type f -name README.md | head -n 1)"
HANDOFF_PATH="$(find "${UNZIP_DIR}" -type f -name HANDOFF.md | head -n 1)"
OVERVIEW_PATH="$(find "${UNZIP_DIR}" -type f -name OVERVIEW.md | head -n 1)"

if [[ -z "${README_PATH}" || -z "${HANDOFF_PATH}" || -z "${OVERVIEW_PATH}" ]]; then
  echo "Bundle is missing README.md, HANDOFF.md, or OVERVIEW.md." >&2
  exit 1
fi

echo "Checking beginner/public release wording..."
grep -Fq "If You Want Claude Or Codex To Do This For You" "${README_PATH}" || { echo "README is missing the Claude/Codex quick-start prompt." >&2; exit 1; }
grep -Fq "If OpenClaw Fixes This Upstream Later" "${README_PATH}" || { echo "README is missing the upstream-fix guidance section." >&2; exit 1; }
grep -Fq "What This Does Not Mean" "${OVERVIEW_PATH}" || { echo "OVERVIEW is missing the scope clarification section." >&2; exit 1; }
grep -Fq "Do not trust the install unless the verifier passes." "${HANDOFF_PATH}" || { echo "HANDOFF is missing the independent verification warning." >&2; exit 1; }

echo "Public release review passed."
echo "Bundle: ${ZIP_PATH}"
