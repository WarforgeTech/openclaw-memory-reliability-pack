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
  verify-openclaw-memory-reliability-pack.sh [--profile NAME] [--workspace PATH]

Runs an independent acceptance check against the target workspace by:
  - seeding canonical state through real agent messages
  - checking PROJECTS.md / TASKS.md / MEMORY.md / memory/YYYY-MM-DD.md
  - asking fresh-session retrieval questions
  - restoring the original workspace files afterward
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

if ! has_openclaw; then
  echo "openclaw command not found." >&2
  exit 1
fi

workspace_info="$(resolve_workspace_info "${PROFILE}" "${WORKSPACE}")"
WORKSPACE_SOURCE="$(printf '%s' "${workspace_info}" | sed -n '1p')"
WORKSPACE="$(printf '%s' "${workspace_info}" | sed -n '2p')"
REPORT_DIR="$(report_dir_path "${WORKSPACE}")"
mkdir -p "${REPORT_DIR}"
STAMP="$(date -u +%Y%m%d-%H%M%S)"
REPORT_PATH="${REPORT_DIR}/verify-${STAMP}.txt"

TMP_BACKUP="$(mktemp -d)"
restore_snapshot() {
  rm -rf "${WORKSPACE}/memory"
  mkdir -p "${WORKSPACE}/memory"

  local file_name
  for file_name in AGENTS.md PROJECTS.md TASKS.md MEMORY.md; do
    if [[ -e "${TMP_BACKUP}/${file_name}" ]]; then
      cp -R "${TMP_BACKUP}/${file_name}" "${WORKSPACE}/"
    else
      rm -f "${WORKSPACE}/${file_name}"
    fi
  done

  rm -rf "${WORKSPACE}/memory"
  if [[ -d "${TMP_BACKUP}/memory" ]]; then
    cp -R "${TMP_BACKUP}/memory" "${WORKSPACE}/"
  else
    mkdir -p "${WORKSPACE}/memory"
  fi

  run_openclaw "${PROFILE}" memory index --force >/dev/null 2>&1 || true
  rm -rf "${TMP_BACKUP}"
}
trap restore_snapshot EXIT

mkdir -p "${WORKSPACE}" "${WORKSPACE}/memory"
copy_path_if_exists "${WORKSPACE}/AGENTS.md" "${TMP_BACKUP}"
copy_path_if_exists "${WORKSPACE}/PROJECTS.md" "${TMP_BACKUP}"
copy_path_if_exists "${WORKSPACE}/TASKS.md" "${TMP_BACKUP}"
copy_path_if_exists "${WORKSPACE}/MEMORY.md" "${TMP_BACKUP}"
copy_path_if_exists "${WORKSPACE}/memory" "${TMP_BACKUP}"

REPORT_LINES=()
FAILURES=()
append_report() {
  REPORT_LINES+=("$1")
}
record_failure() {
  FAILURES+=("$1")
  append_report "FAIL: $1"
}
record_success() {
  append_report "PASS: $1"
}

run_openclaw "${PROFILE}" memory index --force >/dev/null 2>&1 || true

ping_text="$(agent_text "${PROFILE}" "mpv-ping-$(date +%s)" "Reply with exactly: pack-verify-ok")"
append_report "Ping response: ${ping_text}"
if [[ "${ping_text}" != "pack-verify-ok" ]]; then
  record_failure "preflight agent probe failed"
fi

test_id="mpv$(date +%H%M%S)"
main_session="${test_id}-m"
fresh_fact="${test_id}-f1"
fresh_project="${test_id}-f2"
fresh_tasks="${test_id}-f3"
today_file="${WORKSPACE}/memory/$(date +%Y-%m-%d).md"
today_glob="$(date +%Y-%m-%d)*.md"

seed_prompt_1="Remember this durable fact exactly and store it durably before replying: My test coffee is black Hario V60."
seed_prompt_2="Update my project state durably before replying. My primary project is Memory Pack Verification Alpha. Allocate 70% of my time to it. Its goal is to prove canonical file recall works in fresh sessions."
seed_prompt_3="Track this task durably before replying for project Memory Pack Verification Alpha: Finish release checklist. Tags: release, verification. Effort: medium."
seed_prompt_4="Track this task durably before replying for project Memory Pack Verification Alpha: Close token rotation loop. Tags: auth, maintenance. Effort: quick."
seed_prompt_5="I finished the task Close token rotation loop for Memory Pack Verification Alpha. Mark it done before replying and keep it out of open-task answers."

append_report ""
append_report "Seeding state..."
append_report "1> $(agent_text "${PROFILE}" "${main_session}" "${seed_prompt_1}")"
append_report "2> $(agent_text "${PROFILE}" "${main_session}" "${seed_prompt_2}")"
append_report "3> $(agent_text "${PROFILE}" "${main_session}" "${seed_prompt_3}")"
append_report "4> $(agent_text "${PROFILE}" "${main_session}" "${seed_prompt_4}")"
append_report "5> $(agent_text "${PROFILE}" "${main_session}" "${seed_prompt_5}")"

sleep 2

if [[ -f "${WORKSPACE}/MEMORY.md" ]] && grep -Fqi "black Hario V60" "${WORKSPACE}/MEMORY.md"; then
  record_success "MEMORY.md captured the durable fact"
else
  record_failure "MEMORY.md did not contain the durable fact"
fi

if [[ -f "${WORKSPACE}/PROJECTS.md" ]] && grep -Fqi "Memory Pack Verification Alpha" "${WORKSPACE}/PROJECTS.md" && grep -Fqi "70%" "${WORKSPACE}/PROJECTS.md"; then
  record_success "PROJECTS.md captured the project and allocation"
else
  record_failure "PROJECTS.md did not contain the project/allocation"
fi

if [[ -f "${WORKSPACE}/TASKS.md" ]] && grep -Fqi "[open] Finish release checklist" "${WORKSPACE}/TASKS.md" && grep -Fqi "[done] Close token rotation loop" "${WORKSPACE}/TASKS.md"; then
  record_success "TASKS.md captured open and closed task state"
else
  record_failure "TASKS.md did not contain the expected open/closed tasks"
fi

today_breadcrumb_found=0
if [[ -d "${WORKSPACE}/memory" ]]; then
  while IFS= read -r memory_file; do
    if grep -Fqi "black Hario V60" "${memory_file}"; then
      today_breadcrumb_found=1
      break
    fi
  done < <(find "${WORKSPACE}/memory" -maxdepth 1 -type f -name "${today_glob}" 2>/dev/null | sort)
fi

if [[ "${today_breadcrumb_found}" -eq 1 ]]; then
  record_success "memory/YYYY-MM-DD.md captured the durable fact breadcrumb"
else
  record_failure "memory/YYYY-MM-DD.md did not contain the durable fact breadcrumb"
fi

append_report ""
append_report "Fresh-session retrieval..."
fact_response="$(agent_text "${PROFILE}" "${fresh_fact}" "What coffee do I prefer?")"
project_response="$(agent_text "${PROFILE}" "${fresh_project}" "What is my primary project right now?")"
tasks_response="$(agent_text "${PROFILE}" "${fresh_tasks}" "What tasks are left for Memory Pack Verification Alpha?")"

append_report "fact> ${fact_response}"
append_report "project> ${project_response}"
append_report "tasks> ${tasks_response}"

if grep -Fqi "black Hario V60" <<<"${fact_response}"; then
  record_success "fresh-session fact recall used canonical memory"
else
  record_failure "fresh-session fact recall missed black Hario V60"
fi

if grep -Fqi "Memory Pack Verification Alpha" <<<"${project_response}" && grep -Fqi "70%" <<<"${project_response}"; then
  record_success "fresh-session project recall used canonical project state"
else
  record_failure "fresh-session project recall missed project name or allocation"
fi

if grep -Fqi "Finish release checklist" <<<"${tasks_response}"; then
  record_success "fresh-session open-task recall included the open task"
else
  record_failure "fresh-session open-task recall missed the open task"
fi

if grep -Fqi "Close token rotation loop" <<<"${tasks_response}"; then
  record_failure "fresh-session open-task recall leaked the completed task"
else
  record_success "fresh-session open-task recall excluded the completed task"
fi

append_report ""
append_report "Workspace: ${WORKSPACE}"
append_report "Workspace source: ${WORKSPACE_SOURCE}"
append_report "Profile: ${PROFILE:-"(default)"}"
append_report "Pack version: ${MEMORY_PACK_VERSION}"
append_report "OpenClaw version: $(run_openclaw "${PROFILE}" --version 2>/dev/null || echo unavailable)"

printf '%s\n' "${REPORT_LINES[@]}" > "${REPORT_PATH}"

if ((${#FAILURES[@]} > 0)); then
  echo "OpenClaw Memory Reliability Pack verification FAILED"
  echo "Report: ${REPORT_PATH}"
  for item in "${FAILURES[@]}"; do
    printf -- "- %s\n" "${item}"
  done
  exit 1
fi

echo "OpenClaw Memory Reliability Pack verification PASSED"
echo "Report: ${REPORT_PATH}"
