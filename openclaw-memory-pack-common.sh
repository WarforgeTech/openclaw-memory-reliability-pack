#!/usr/bin/env bash
set -euo pipefail

MEMORY_PACK_VERSION="${MEMORY_PACK_VERSION:-2.0.0}"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BLOCK_START="<!-- OPENCLAW MEMORY RELIABILITY PACK START -->"
BLOCK_END="<!-- OPENCLAW MEMORY RELIABILITY PACK END -->"

trim() {
  local value="$1"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  printf '%s' "${value}"
}

expand_home_path() {
  local value="$1"
  case "${value}" in
    "~")
      printf '%s\n' "${HOME}"
      ;;
    "~/"*)
      printf '%s\n' "${HOME}/${value#~/}"
      ;;
    *)
      printf '%s\n' "${value}"
      ;;
  esac
}

resolve_pack_dir() {
  local bundled_dir="${SCRIPT_DIR}/memory-reliability-pack"
  local repo_dir="${SCRIPT_DIR}/../assets/memory-reliability-pack"
  if [[ -d "${bundled_dir}" ]]; then
    printf '%s\n' "${bundled_dir}"
    return 0
  fi
  if [[ -d "${repo_dir}" ]]; then
    printf '%s\n' "${repo_dir}"
    return 0
  fi
  echo "Could not locate memory-reliability-pack templates beside the script or in ../assets." >&2
  return 1
}

has_openclaw() {
  command -v openclaw >/dev/null 2>&1
}

run_openclaw() {
  local profile="$1"
  shift
  local cmd=(openclaw)
  if [[ -n "${profile}" ]]; then
    cmd+=(--profile "${profile}")
  fi
  "${cmd[@]}" "$@"
}

get_configured_workspace() {
  local profile="$1"
  if ! has_openclaw; then
    return 1
  fi
  local output
  if ! output="$(run_openclaw "${profile}" config get agents.defaults.workspace 2>/dev/null)"; then
    return 1
  fi
  output="$(trim "${output}")"
  if [[ -z "${output}" ]]; then
    return 1
  fi
  expand_home_path "${output}"
}

get_env_workspace() {
  local output="${OPENCLAW_WORKSPACE_DIR:-${CLAWDBOT_WORKSPACE_DIR:-}}"
  output="$(trim "${output}")"
  if [[ -z "${output}" ]]; then
    return 1
  fi
  expand_home_path "${output}"
}

default_workspace_path() {
  local profile="$1"
  if [[ -n "${profile}" ]]; then
    printf '%s\n' "${HOME}/.openclaw-${profile}/workspace"
  else
    printf '%s\n' "${HOME}/.openclaw/workspace"
  fi
}

resolve_workspace_info() {
  local profile="$1"
  local explicit_workspace="$2"
  local source="default"
  local resolved=""

  if [[ -n "${explicit_workspace}" ]]; then
    resolved="$(expand_home_path "${explicit_workspace}")"
    source="flag"
  elif resolved="$(get_configured_workspace "${profile}" 2>/dev/null)"; then
    source="config"
  elif resolved="$(get_env_workspace 2>/dev/null)"; then
    source="env"
  else
    resolved="$(default_workspace_path "${profile}")"
    source="default"
  fi

  printf '%s\n%s\n' "${source}" "${resolved}"
}

json_payload_text() {
  node -e '
    let input = "";
    process.stdin.setEncoding("utf8");
    process.stdin.on("data", (chunk) => { input += chunk; });
    process.stdin.on("end", () => {
      const payload = JSON.parse(input);
      if (payload?.status !== "ok") {
        console.error(JSON.stringify(payload, null, 2));
        process.exit(2);
      }
      const texts = (payload?.result?.payloads ?? [])
        .map((entry) => (typeof entry?.text === "string" ? entry.text : ""))
        .filter(Boolean);
      process.stdout.write(texts.join("\n").trim());
    });
  '
}

agent_text() {
  local profile="$1"
  local session_id="$2"
  local prompt="$3"
  local json
  json="$(run_openclaw "${profile}" agent --session-id "${session_id}" --message "${prompt}" --json)"
  printf '%s' "${json}" | json_payload_text
}

report_dir_path() {
  local workspace="$1"
  printf '%s\n' "${workspace}/.memory-reliability-pack-reports"
}

latest_backup_dir() {
  local workspace="$1"
  local backups_dir="${workspace}/.memory-reliability-pack-backups"
  if [[ ! -d "${backups_dir}" ]]; then
    return 1
  fi
  find "${backups_dir}" -mindepth 1 -maxdepth 1 -type d | sort | tail -n 1
}

write_manifest_env() {
  local target="$1"
  local profile="$2"
  local workspace="$3"
  local workspace_source="$4"
  local timestamp="$5"
  local created_files="$6"
  cat > "${target}" <<EOF
MEMORY_PACK_VERSION='${MEMORY_PACK_VERSION}'
PROFILE='${profile}'
WORKSPACE='${workspace}'
WORKSPACE_SOURCE='${workspace_source}'
TIMESTAMP='${timestamp}'
CREATED_FILES='${created_files}'
EOF
}

copy_path_if_exists() {
  local source_path="$1"
  local target_dir="$2"
  if [[ -e "${source_path}" ]]; then
    cp -R "${source_path}" "${target_dir}/"
  fi
}
