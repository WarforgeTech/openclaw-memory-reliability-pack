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
  uninstall-openclaw-memory-reliability-pack.sh [--profile NAME] [--workspace PATH]

Restores the latest backup from .memory-reliability-pack-backups and removes the
managed AGENTS block if no backup of AGENTS.md exists.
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
PACK_DIR="$(resolve_pack_dir)"
latest_backup="$(latest_backup_dir "${WORKSPACE}" || true)"

if [[ -z "${latest_backup}" ]]; then
  echo "No backup directory found under ${WORKSPACE}/.memory-reliability-pack-backups" >&2
  exit 1
fi

manifest="${latest_backup}/manifest.env"
if [[ -f "${manifest}" ]]; then
  # shellcheck disable=SC1090
  source "${manifest}"
else
  CREATED_FILES=""
fi

restored=()
removed=()
warnings=()

restore_if_present() {
  local name="$1"
  if [[ -e "${latest_backup}/${name}" ]]; then
    cp -R "${latest_backup}/${name}" "${WORKSPACE}/"
    restored+=("${name}")
  fi
}

restore_if_present "AGENTS.md"
restore_if_present "PROJECTS.md"
restore_if_present "TASKS.md"
restore_if_present "MEMORY.md"

if [[ ! -e "${latest_backup}/AGENTS.md" && -f "${WORKSPACE}/AGENTS.md" ]]; then
  tmp_file="$(mktemp)"
  awk \
    -v start="${BLOCK_START}" \
    -v end="${BLOCK_END}" '
      $0 == start { skipping = 1; next }
      $0 == end { skipping = 0; next }
      !skipping { print }
    ' "${WORKSPACE}/AGENTS.md" > "${tmp_file}"
  mv "${tmp_file}" "${WORKSPACE}/AGENTS.md"
  restored+=("AGENTS.md (managed block removed)")
fi

created_files=()
if [[ -n "${CREATED_FILES:-}" ]]; then
  IFS=' ' read -r -a created_files <<< "${CREATED_FILES}"
fi
if ((${#created_files[@]} > 0)); then
  for file_name in "${created_files[@]}"; do
    [[ -z "${file_name}" ]] && continue
    if [[ -e "${latest_backup}/${file_name}" || ! -f "${WORKSPACE}/${file_name}" ]]; then
      continue
    fi
    if cmp -s "${WORKSPACE}/${file_name}" "${PACK_DIR}/${file_name}"; then
      rm -f "${WORKSPACE}/${file_name}"
      removed+=("${file_name}")
    else
      warnings+=("${file_name} was created by the pack but now differs from the template, so it was left in place.")
    fi
  done
fi

if has_openclaw; then
  run_openclaw "${PROFILE}" memory index --force >/dev/null 2>&1 || true
fi

echo "Uninstalled OpenClaw Memory Reliability Pack v${MEMORY_PACK_VERSION}"
echo "Workspace: ${WORKSPACE}"
echo "Restored from: ${latest_backup}"

if ((${#restored[@]} > 0)); then
  echo
  echo "Restored:"
  for item in "${restored[@]}"; do
    printf -- "- %s\n" "${item}"
  done
fi

if ((${#removed[@]} > 0)); then
  echo
  echo "Removed pack-created files:"
  for item in "${removed[@]}"; do
    printf -- "- %s\n" "${item}"
  done
fi

if ((${#warnings[@]} > 0)); then
  echo
  echo "Warnings:"
  for item in "${warnings[@]}"; do
    printf -- "- %s\n" "${item}"
  done
fi
