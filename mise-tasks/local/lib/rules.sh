# The rules of the repository that run, and the reasons of the rules that are off.
# A task sources it after common.sh and kotlin.sh. check_repository also needs github-actions.sh,
# gradle.sh, mise.sh, shell.sh and sync.sh.
# shellcheck shell=bash

# Fails when a rule of Hardening is off without a reason. The reason is a
# comment in the lines just above, with no blank line between them.
check_reasons() {
  local file found line missing=""
  # An assignment: set -e does not see the failure of a process substitution.
  found="$(rules_turned_off)"
  while IFS=: read -r file line _; do
    if [[ -z "${file}" ]] || is_generated "${PROJECT_PATH}/${file}" || has_reason "${PROJECT_PATH}/${file}" "${line}"; then
      continue
    fi
    missing="${missing}  ${file}:${line}"$'\n'
  done <<<"${found}"
  if [[ -z "${missing}" ]]; then
    return
  fi
  fail "A rule of Hardening is off without a reason. Write the reason in a comment just above:"$'\n'"${missing}"
}

# Runs the checks of the repository. HARDENING_SKIP in mise.toml turns one
# off, with a reason.
check_repository() {
  if ! is_skipped github-actions-ci; then
    check_actionlint
    check_ci
  fi
  if ! is_skipped github-actions-order; then
    check_workflow_order
  fi
  if ! is_skipped github-actions-security; then
    check_workflows
  fi
  if ! is_skipped gradle-checksum; then
    check_gradle_checksum
  fi
  if ! is_skipped mise-lock; then
    check_mise_lock
  fi
  if ! is_skipped project-tasks; then
    check_project_tasks
  fi
  if ! is_skipped shell; then
    check_shell
    check_workflow_options
  fi
}

# Whether a comment gives a reason above the line: the lines above, up to
# a blank line, hold a comment that is not a suppression.
has_reason() {
  local file_path="$1" line="$2"
  awk -v target="${line}" '
    NR < target { lines[NR] = $0 }
    END {
      for (n = target - 1; n >= 1; n--) {
        if (lines[n] ~ /^[[:space:]]*$/) exit 1
        if (lines[n] ~ /^[[:space:]]*(\/\/|#)/ && lines[n] !~ /ignore(_for_file)?:|Suppress|zizmor:|options-check:|hardening: keep|[<>]{3} hardening/) exit 0
      }
      exit 1
    }
  ' "${file_path}"
}

# Each line that turns a rule of Hardening off, as file:line:text. A project can have @Suppress and
# zizmor: ignore without Hardening: they count only when their rule is active.
rules_turned_off() {
  local kotlin_rules
  local -a patterns=()
  kotlin_rules="$(active_kotlin_rules)" || return
  if [[ -n "${kotlin_rules}" ]]; then
    # The Kotlin programs take each of these forms: "all", "no_else", "hardening:no_else", "hardening.no_else".
    patterns+=(-e "Suppress(Warnings)?\\(.*\"(all|ALL|All|(hardening[:.])?(${kotlin_rules// /|}))\"")
  fi
  if ! is_skipped github-actions-security; then
    patterns+=(-e 'zizmor: ignore')
  fi
  git -C "${PROJECT_PATH}" grep \
    -e 'ignore(_for_file)?:.*hardening/' \
    -e '^HARDENING_(AUDIT|KOTLIN|SHELL)_EXCLUDE' \
    -e '(# options-check|// hardening): keep' \
    -e '^HARDENING_SKIP' \
    "${patterns[@]}" \
    --extended-regexp --line-number \
    -- . ':!*.md' || true
}
