# The rules github-actions-ci, github-actions-order and github-actions-security.
# A task sources it after common.sh.
# shellcheck shell=bash

# Runs actionlint on the workflows that a person writes (rule github-actions-ci).
# hardening-rule: github-actions-ci
check_actionlint() {
  local file
  local -a files=()
  while IFS= read -r -d '' file; do
    if ! is_generated "${PROJECT_PATH}/${file}"; then
      files+=("${file}")
    fi
  done < <(workflow_files)
  if ((${#files[@]} == 0)); then
    return
  fi
  # actionlint 1.7.12 does not know concurrency.queue of GitHub (rhysd/actionlint, issue 657).
  if ! (cd "${PROJECT_PATH}" && actionlint -ignore 'unexpected key "queue" for "concurrency" section' "${files[@]}"); then
    fail "actionlint reports a problem in a workflow (rule github-actions-ci)."
  fi
}

# The gate job of ci.yml, and a timeout for each job (rule github-actions-ci).
# hardening-rule: github-actions-ci
check_ci() {
  local found
  found="$(ci_findings)"
  if [[ -z "${found}" ]]; then
    return
  fi
  fail "A workflow does not follow the rule github-actions-ci:"$'\n'"${found}"
}

# Fails when a key of a workflow is out of order: keys sorted without case,
# jobs last, each job after its needs, then by name (rule github-actions-order).
# hardening-rule: github-actions-order
check_workflow_order() {
  local file found
  found="$(
    while IFS= read -r -d '' file; do
      if is_generated "${PROJECT_PATH}/${file}"; then
        continue
      fi
      workflow_order_findings "${file}"
    done < <(workflow_files)
  )"
  if [[ -z "${found}" ]]; then
    return
  fi
  fail "A key of a workflow is out of order:"$'\n'"${found}"
}

# Runs zizmor on the workflows, with the configuration of write_zizmor_config.
# hardening-rule: github-actions-security
check_workflows() {
  local config_path status=0
  if [[ ! -d "${PROJECT_PATH}/.github/workflows" ]]; then
    return
  fi
  config_path="$(mktemp)"
  write_zizmor_config "${config_path}"
  zizmor --config="${config_path}" --offline "${PROJECT_PATH}/.github/workflows" || status=$?
  rm -f "${config_path}"
  return "${status}"
}

# The jobs with a runner and without timeout-minutes, in all the workflows.
# A job that calls a workflow has no runner. The faults of the gate job and of
# the concurrency, in ci.yml (rule github-actions-ci).
ci_findings() {
  local file
  while IFS= read -r -d '' file; do
    if is_generated "${PROJECT_PATH}/${file}"; then
      continue
    fi
    # The $ names are variables of yq and of awk, and the backticks are text, not commands.
    # shellcheck disable=SC2016
    {
      yq '["concurrency", (.concurrency["cancel-in-progress"] // "" | tostring)] | @tsv' "${PROJECT_PATH}/${file}"
      yq '.jobs // {} | to_entries | .[] | ["job", .key, (.key | line), (.value.if // ""),
        ((.value.needs // []) | [] + . | join(" ")), (.value | has("runs-on")), (.value | has("timeout-minutes"))] | @tsv' \
        "${PROJECT_PATH}/${file}"
    } | awk -F '\t' -v file="${file}" '
      function report(line, message) { printf "  %s:%s: %s\n", file, line, message }
      function check_gate(  i, list) {
        if (!("check-all-jobs" in needs)) {
          report(1, "no job `check-all-jobs`: add the gate job")
          return
        }
        if (condition["check-all-jobs"] != "always()") report(at["check-all-jobs"], "job `check-all-jobs` runs with `if: always()`")
        split(needs["check-all-jobs"], list, " ")
        for (i in list) needed[list[i]] = 1
        for (i = 1; i <= count; i++) {
          if (names[i] != "check-all-jobs" && !(names[i] in needed)) report(at[names[i]], "job `" names[i] "` is not in the needs of `check-all-jobs`")
        }
      }
      $1 == "concurrency" { cancel = $2 }
      $1 == "job" {
        names[++count] = $2
        at[$2] = $3
        condition[$2] = $4
        needs[$2] = $5
        if ($6 == "true" && $7 == "false") report($3, "job `" $2 "` has no `timeout-minutes`")
      }
      END {
        if (file != ".github/workflows/ci.yml") exit
        check_gate()
        if (cancel !~ /github\.event_name == .pull_request./) report(1, "set the concurrency of the rule: a new push to a pull request cancels its old run")
      }
    '
  done < <(workflow_files)
}

# Whether the project has a gh aw workflow: a lock file in git, with its
# source in git. gh aw opens its pull requests with the token of the workflow.
has_agentic_workflow() {
  local file
  while IFS= read -r -d '' file; do
    if [[ "$(workflow_source "${file}")" == *.md ]]; then
      return 0
    fi
  done < <(git -C "${PROJECT_PATH}" ls-files -z -- '.github/workflows/*.lock.yml')
  return 1
}

# The keys out of order in one workflow, one line each: the keys of each map,
# then the jobs by the depth of their needs. yq gives the keys, awk the order.
workflow_order_findings() {
  local file="$1"
  {
    # $p is a variable of yq, not of the shell.
    # shellcheck disable=SC2016
    yq '.. | select(tag == "!!map") | (path | join("/")) as $p | keys | .[] | ["key", $p, ., line] | @tsv' \
      "${PROJECT_PATH}/${file}"
    yq '.jobs // {} | to_entries | .[] | ["job", .key, ((.value.needs // []) | [] + . | join(" ")), (.key | line)] | @tsv' \
      "${PROJECT_PATH}/${file}"
  } | awk -F '\t' -v file="${file}" '
    function report(line, message) { printf "  %s:%s: %s\n", file, line, message }
    $1 == "key" && $2 == "jobs" { next }
    $1 == "key" && $2 == "" && jobs_seen { report($4, "`" $3 "` comes after `jobs`: jobs is the last key") }
    $1 == "key" && $2 == "" && $3 == "jobs" { jobs_seen = 1; next }
    $1 == "key" {
      if ($2 in last && last[$2] > tolower($3)) report($4, "`" $3 "` comes before `" shown[$2] "`")
      last[$2] = tolower($3)
      shown[$2] = $3
      next
    }
    {
      level = 0
      count = split($3, needs, " ")
      for (n = 1; n <= count; n++) {
        if (!(needs[n] in levels)) { report($4, "job `" $2 "` goes after `" needs[n] "`, which it needs"); continue }
        if (levels[needs[n]] + 1 > level) level = levels[needs[n]] + 1
      }
      levels[$2] = level
      if (seen && (previous > level || (previous == level && previous_name > tolower($2)))) {
        report($4, "job `" $2 "` comes before `" previous_shown "`: jobs go by their needs, then by name")
      }
      seen = 1
      previous = level
      previous_name = tolower($2)
      previous_shown = $2
    }
  '
}

# Writes the zizmor configuration: the one of the project keeps its
# exceptions, and the one of Hardening wins on the same keys.
write_zizmor_config() {
  local hardening_config_path="${HARDENING_PATH}/tools/repo/zizmor.yml" project_config_path
  cp "${hardening_config_path}" "$1"
  for project_config_path in "${PROJECT_PATH}/.github/zizmor.yml" "${PROJECT_PATH}/zizmor.yml"; do
    if [[ ! -f "${project_config_path}" ]]; then
      continue
    fi
    # shellcheck disable=SC2016 # $item is a variable of yq, not of the shell.
    yq eval-all '. as $item ireduce ({}; . * $item)' "${project_config_path}" "${hardening_config_path}" >"$1"
  done
}
