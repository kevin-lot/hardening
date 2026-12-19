# The rules mise-lock and project-tasks.
# A task sources it after common.sh. Its functions use sync.sh: the task sources it too.
# shellcheck shell=bash

# Fails when the tools of mise are not locked: mise.lock in git, and
# MISE_LOCKED in the CI. A locked setting in mise.toml would also lock the
# global tools of each computer: mise reads locked_scopes only globally.
# hardening-rule: mise-lock
check_mise_lock() {
  local found
  if ! git -C "${PROJECT_PATH}" ls-files --error-unmatch mise.toml >/dev/null 2>&1; then
    return
  fi
  if ! git -C "${PROJECT_PATH}" ls-files --error-unmatch mise.lock >/dev/null 2>&1; then
    fail "mise.lock is not in git. Run mise lock, then add mise.lock to git."
  fi
  found="$(mise_lock_findings)"
  if [[ -z "${found}" ]]; then
    return
  fi
  fail "The CI does not install with the lock. Set MISE_LOCKED: \"1\" in the env of the workflow, of the job or of the step:"$'\n'"${found}"
}

# Fails when a task of the project is not in the group local (rule project-tasks).
# hardening-rule: project-tasks
check_project_tasks() {
  local found
  found="$(project_task_findings)" || return
  if [[ -z "${found}" ]]; then
    return
  fi
  fail "A task of the project is not in mise-tasks/local/, or a task of mise-tasks/generated/ is not a copy of Hardening (rule project-tasks):"$'\n'"${found}"
}

# The steps of jdx/mise-action without MISE_LOCKED "1" in their env, the env
# of their job or the env of the workflow (rule mise-lock). A finding in a gh
# aw lock file names its source first: the lock file is generated.
mise_lock_findings() {
  local file prefix source suffix
  while IFS= read -r -d '' file; do
    source="$(workflow_source "${file}")"
    if [[ -z "${source}" ]]; then
      continue
    fi
    prefix=""
    suffix=""
    if [[ "${source}" != "${file}" ]]; then
      prefix="${source} ("
      suffix=")"
    fi
    # The $ names are variables of yq, and the backticks are text, not commands.
    # shellcheck disable=SC2016
    FILE="${file}" PREFIX="${prefix}" SUFFIX="${suffix}" yq '
      (.env.MISE_LOCKED // "") as $workflow | .jobs // {} | to_entries | .[] | .key as $job
      | (.value.env.MISE_LOCKED // $workflow) as $locked | .value.steps // [] | .[]
      | select((.uses // "") | test("^jdx/mise-action@"))
      | select(((.env.MISE_LOCKED // $locked) | tostring) != "1")
      | "  " + strenv(PREFIX) + strenv(FILE) + ":" + (line | tostring) + strenv(SUFFIX) + ": job `" + $job + "`: jdx/mise-action does not install with the lock"
    ' "${PROJECT_PATH}/${file}" | grep --invert-match '^$' || true
  done < <(workflow_files)
}

# The tasks in git that the project gives without the group local, one on each line. A copy of
# Hardening in its folder of copies is not a finding: check_synced_files checks this folder. mise
# gives the list: a sourced file that is not executable is not a task.
project_task_findings() {
  local file_path found name root_path source tasks
  # mise gives the real path of a task, also when the path of the project has a link.
  root_path="$(realpath "${PROJECT_PATH}")"
  tasks="$(mise --cd "${PROJECT_PATH}" tasks ls --hidden --json --no-global)" || fail "mise does not list the tasks of the project."
  found="$(yq --input-format=json --output-format=tsv \
    '[.[] | select(.name | test("^local:") | not) | [.source, .name]]' <<<"${tasks}")" || fail "yq does not read the tasks of the project."
  while IFS=$'\t' read -r source name; do
    file_path="${source#"${root_path}/"}"
    if [[ "${file_path%/*}" == "${SYNC_TASKS_FOLDER}" ]] && has_sync_mark "${source}"; then
      continue
    fi
    if [[ -n "${source}" ]] && git -C "${PROJECT_PATH}" ls-files --error-unmatch -- "${source}" >/dev/null 2>&1; then
      echo "  ${file_path}: ${name}"
    fi
  done <<<"${found}"
}
