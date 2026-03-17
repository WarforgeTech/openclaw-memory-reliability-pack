#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="${SCRIPT_DIR}"
STAMP="$(date +%Y%m%d-%H%M%S)"
PACKAGE_NAME="openclaw-memory-reliability-pack-${STAMP}"
OUT_ROOT="${ROOT_DIR}/.artifacts/client-bundles"
OUT_DIR="${OUT_ROOT}/${PACKAGE_NAME}"
ZIP_PATH="${OUT_ROOT}/${PACKAGE_NAME}.zip"

mkdir -p "${OUT_DIR}"

cp "${ROOT_DIR}/README.md" "${OUT_DIR}/README.md"
cp "${ROOT_DIR}/HANDOFF.md" "${OUT_DIR}/HANDOFF.md"
cp "${ROOT_DIR}/OVERVIEW.md" "${OUT_DIR}/OVERVIEW.md"
cp "${ROOT_DIR}/ISSUE-DRAFT.md" "${OUT_DIR}/ISSUE-DRAFT.md"
cp "${ROOT_DIR}/install-openclaw-memory-reliability-pack.sh" "${OUT_DIR}/install-openclaw-memory-reliability-pack.sh"
cp "${ROOT_DIR}/verify-openclaw-memory-reliability-pack.sh" "${OUT_DIR}/verify-openclaw-memory-reliability-pack.sh"
cp "${ROOT_DIR}/collect-openclaw-memory-pack-debug.sh" "${OUT_DIR}/collect-openclaw-memory-pack-debug.sh"
cp "${ROOT_DIR}/uninstall-openclaw-memory-reliability-pack.sh" "${OUT_DIR}/uninstall-openclaw-memory-reliability-pack.sh"
cp "${ROOT_DIR}/smoke-test-openclaw-memory-reliability-pack.sh" "${OUT_DIR}/smoke-test-openclaw-memory-reliability-pack.sh"
cp "${ROOT_DIR}/openclaw-memory-pack-common.sh" "${OUT_DIR}/openclaw-memory-pack-common.sh"
cp "${ROOT_DIR}/railway-gate-openclaw-memory-reliability-pack.sh" "${OUT_DIR}/railway-gate-openclaw-memory-reliability-pack.sh"
cp -R "${ROOT_DIR}/memory-reliability-pack" "${OUT_DIR}/memory-reliability-pack"

chmod +x "${OUT_DIR}/install-openclaw-memory-reliability-pack.sh"
chmod +x "${OUT_DIR}/verify-openclaw-memory-reliability-pack.sh"
chmod +x "${OUT_DIR}/collect-openclaw-memory-pack-debug.sh"
chmod +x "${OUT_DIR}/uninstall-openclaw-memory-reliability-pack.sh"
chmod +x "${OUT_DIR}/smoke-test-openclaw-memory-reliability-pack.sh"
chmod +x "${OUT_DIR}/railway-gate-openclaw-memory-reliability-pack.sh"

(
  cd "${OUT_ROOT}"
  rm -f "${ZIP_PATH}"
  zip -qr "${ZIP_PATH}" "${PACKAGE_NAME}"
)

if command -v shasum >/dev/null 2>&1; then
  (
    cd "${OUT_ROOT}"
    shasum -a 256 "${PACKAGE_NAME}.zip" > "${PACKAGE_NAME}.zip.sha256"
  )
fi

cat <<EOF
Built client package

Folder:
${OUT_DIR}

Zip:
${ZIP_PATH}

README:
${OUT_DIR}/README.md
EOF
