#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./openclaw-memory-pack-common.sh
source "${SCRIPT_DIR}/openclaw-memory-pack-common.sh"

PROFILE=""
WORKSPACE=""
DRY_RUN=0

usage() {
cat <<'EOF'
Usage:
  install-openclaw-memory-reliability-pack.sh [--profile NAME] [--workspace PATH] [--dry-run]

Targeting precedence:
  1. --workspace PATH
  2. openclaw config get agents.defaults.workspace
  3. OPENCLAW_WORKSPACE_DIR / CLAWDBOT_WORKSPACE_DIR when present
  4. fallback default workspace

This installer is idempotent and non-destructive:
  - existing AGENTS.md is preserved and patched only inside the managed block
  - PROJECTS.md / TASKS.md / MEMORY.md are only created if missing
  - existing files are backed up before modification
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
    --dry-run)
      DRY_RUN=1
      shift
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
BLOCK_FILE="${PACK_DIR}/AGENTS.block.md"

OPENCLAW_FOUND=0
if has_openclaw; then
  OPENCLAW_FOUND=1
fi

warnings=()
created_if_missing=()
existing_files=()

if [[ -f "${WORKSPACE}/PROJECTS.md" ]]; then
  warnings+=("PROJECTS.md already exists and will be preserved.")
  existing_files+=("PROJECTS.md")
else
  created_if_missing+=("PROJECTS.md")
fi

if [[ -f "${WORKSPACE}/TASKS.md" ]]; then
  warnings+=("TASKS.md already exists and will be preserved.")
  existing_files+=("TASKS.md")
else
  created_if_missing+=("TASKS.md")
fi

if [[ -f "${WORKSPACE}/MEMORY.md" ]]; then
  warnings+=("MEMORY.md already exists and will be preserved.")
  existing_files+=("MEMORY.md")
else
  created_if_missing+=("MEMORY.md")
fi

if [[ "${OPENCLAW_FOUND}" -eq 0 ]]; then
  warnings+=("openclaw command not found. Hooks and memory reindex will be skipped.")
fi

if [[ "${WORKSPACE_SOURCE}" == "env" ]]; then
  warnings+=("Workspace came from OPENCLAW_WORKSPACE_DIR or CLAWDBOT_WORKSPACE_DIR because config lookup did not return a workspace.")
fi

if [[ "${WORKSPACE_SOURCE}" == "default" ]]; then
  warnings+=("Workspace could not be resolved from config or workspace environment variables. Fallback default will be used.")
fi

if [[ -f "${WORKSPACE}/AGENTS.md" ]] && ! grep -Fq "${BLOCK_START}" "${WORKSPACE}/AGENTS.md"; then
  if grep -Eq 'PROJECTS\.md|TASKS\.md|MEMORY\.md|what.?s left|current focus|canonical files' "${WORKSPACE}/AGENTS.md"; then
    warnings+=("AGENTS.md already contains retrieval/capture language outside the managed block. Review merged rules after install.")
  fi
fi

TIMESTAMP="$(date -u +%Y%m%d-%H%M%S)"
BACKUP_DIR="${WORKSPACE}/.memory-reliability-pack-backups/${TIMESTAMP}"

if [[ "${DRY_RUN}" -eq 0 ]]; then
  mkdir -p "${WORKSPACE}" "${WORKSPACE}/memory" "${BACKUP_DIR}"
fi

backup_if_exists() {
  local target="$1"
  if [[ -e "${target}" && "${DRY_RUN}" -eq 0 ]]; then
    cp -R "${target}" "${BACKUP_DIR}/"
  fi
}

ensure_file_if_missing() {
  local target="$1"
  local template="$2"
  if [[ ! -f "${target}" && "${DRY_RUN}" -eq 0 ]]; then
    cp "${template}" "${target}"
  fi
}

patch_agents_file() {
  local agents_file="$1"
  local tmp_file
  tmp_file="$(mktemp)"

  if grep -Fq "${BLOCK_START}" "${agents_file}"; then
    awk \
      -v start="${BLOCK_START}" \
      -v end="${BLOCK_END}" \
      -v block_file="${BLOCK_FILE}" '
        BEGIN {
          while ((getline line < block_file) > 0) {
            block = block line "\n";
          }
          close(block_file);
        }
        $0 == start {
          print start;
          printf "%s", block;
          skipping = 1;
          next;
        }
        $0 == end {
          skipping = 0;
          print end;
          next;
        }
        !skipping { print }
      ' "${agents_file}" > "${tmp_file}"
  else
    cat "${agents_file}" > "${tmp_file}"
    {
      echo
      echo "${BLOCK_START}"
      cat "${BLOCK_FILE}"
      echo "${BLOCK_END}"
    } >> "${tmp_file}"
  fi

  if [[ "${DRY_RUN}" -eq 0 ]]; then
    mv "${tmp_file}" "${agents_file}"
  else
    rm -f "${tmp_file}"
  fi
}

backup_if_exists "${WORKSPACE}/AGENTS.md"
backup_if_exists "${WORKSPACE}/PROJECTS.md"
backup_if_exists "${WORKSPACE}/TASKS.md"
backup_if_exists "${WORKSPACE}/MEMORY.md"

if [[ ! -f "${WORKSPACE}/AGENTS.md" && "${DRY_RUN}" -eq 0 ]]; then
  cat > "${WORKSPACE}/AGENTS.md" <<'EOF'
# AGENTS.md

Workspace instructions for OpenClaw.
EOF
fi

ensure_file_if_missing "${WORKSPACE}/PROJECTS.md" "${PACK_DIR}/PROJECTS.md"
ensure_file_if_missing "${WORKSPACE}/TASKS.md" "${PACK_DIR}/TASKS.md"
ensure_file_if_missing "${WORKSPACE}/MEMORY.md" "${PACK_DIR}/MEMORY.md"

if [[ -f "${WORKSPACE}/AGENTS.md" || "${DRY_RUN}" -eq 0 ]]; then
  if [[ ! -f "${WORKSPACE}/AGENTS.md" && "${DRY_RUN}" -eq 1 ]]; then
    :
  else
    patch_agents_file "${WORKSPACE}/AGENTS.md"
  fi
fi

if [[ "${DRY_RUN}" -eq 0 ]]; then
  write_manifest_env \
    "${BACKUP_DIR}/manifest.env" \
    "${PROFILE}" \
    "${WORKSPACE}" \
    "${WORKSPACE_SOURCE}" \
    "${TIMESTAMP}" \
    "${created_if_missing[*]-}"
fi

hooks_note="skipped"
reindex_note="skipped"
if [[ "${OPENCLAW_FOUND}" -eq 1 && "${DRY_RUN}" -eq 0 ]]; then
  if run_openclaw "${PROFILE}" hooks enable session-memory >/dev/null 2>&1; then
    hooks_note="enabled"
  else
    hooks_note="best-effort failed"
  fi
  if run_openclaw "${PROFILE}" memory index --force >/dev/null 2>&1; then
    reindex_note="completed"
  else
    reindex_note="best-effort failed"
  fi
fi

mode_label="Installed"
if [[ "${DRY_RUN}" -eq 1 ]]; then
  mode_label="Dry run only"
fi

echo "${mode_label} OpenClaw Memory Reliability Pack v${MEMORY_PACK_VERSION}"
echo
cat <<EOF
Pack dir: ${PACK_DIR}
Profile: ${PROFILE:-"(default)"}
Workspace: ${WORKSPACE}
Workspace source: ${WORKSPACE_SOURCE}
Backup dir: ${BACKUP_DIR}
OpenClaw found: $( [[ "${OPENCLAW_FOUND}" -eq 1 ]] && echo yes || echo no )
Hooks: ${hooks_note}
Memory reindex: ${reindex_note}

Managed files:
- AGENTS.md (managed block only)
- PROJECTS.md (create-if-missing)
- TASKS.md (create-if-missing)
- MEMORY.md (create-if-missing)

Would create if missing:
EOF

if ((${#created_if_missing[@]} > 0)); then
  for item in "${created_if_missing[@]}"; do
    printf -- "- %s\n" "${item}"
  done
else
  echo "- none"
fi

if ((${#existing_files[@]} > 0)); then
  echo
  echo "Existing files preserved:"
  for item in "${existing_files[@]}"; do
    printf -- "- %s\n" "${item}"
  done
fi

if ((${#warnings[@]} > 0)); then
  echo
  echo "Warnings:"
  for warning in "${warnings[@]}"; do
    printf -- "- %s\n" "${warning}"
  done
fi

echo
echo "Next steps:"
echo "- Run: bash verify-openclaw-memory-reliability-pack.sh ${PROFILE:+--profile ${PROFILE}}${PROFILE:+ }${WORKSPACE:+--workspace \"${WORKSPACE}\"}"
echo "- If verification fails, run: bash collect-openclaw-memory-pack-debug.sh ${PROFILE:+--profile ${PROFILE}}${PROFILE:+ }${WORKSPACE:+--workspace \"${WORKSPACE}\"}"
