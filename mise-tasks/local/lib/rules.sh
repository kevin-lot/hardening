# The rules of the repository that run, and the reasons of the rules that are off.
# A task sources it after common.sh. check_repository also needs github-actions.sh, gradle.sh,
# mise.sh, shell.sh and sync.sh.
# shellcheck shell=bash

# Fails when a rule of Hardening is off without a reason. The reason is a
# comment in the lines just above, with no blank line between them.
check_reasons() {
  local file line missing=""
  while IFS=: read -r file line _; do
    if is_generated "${PROJECT_PATH}/${file}" || has_reason "${PROJECT_PATH}/${file}" "${line}"; then
      continue
    fi
    missing="${missing}  ${file}:${line}"$'\n'
  done < <(rules_turned_off)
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
        if (lines[n] ~ /^[[:space:]]*(\/\/|#)/ && lines[n] !~ /ignore(_for_file)?:|Suppress|zizmor:|order-check:|[<>]{3} hardening/) exit 0
      }
      exit 1
    }
  ' "${file_path}"
}

# The ids of the Kotlin rules of Hardening, joined with '|': `hardening:sorted-arguments` in the
# sources is `sorted_arguments`.
kotlin_rule_ids() {
  grep --extended-regexp --no-filename --only-matching --recursive \
    'HardeningRule\(id = "hardening:[a-z-]+"|RuleName\("[a-z_]+"\)' "${HARDENING_PATH}/tools/kotlin/src" \
    | sed --regexp-extended 's/.*"(hardening:)?([a-z_-]+)".*/\2/' | tr '-' '_' | sort --unique | paste --delimiters='|' --serial -
}

# Each line that turns a rule of Hardening off, as file:line:text.
rules_turned_off() {
  # The Kotlin tool takes each of these forms: "all", "no_else", "hardening:no_else", "hardening.no_else".
  git -C "${PROJECT_PATH}" grep --extended-regexp --line-number \
    -e 'ignore(_for_file)?:.*hardening/' \
    -e "Suppress(Warnings)?\\(.*\"(all|ALL|All|(hardening[:.])?($(kotlin_rule_ids)))\"" \
    -e '^HARDENING_(AUDIT|KOTLIN|SHELL)_EXCLUDE' \
    -e '// order-check: keep' \
    -e '^HARDENING_SKIP' \
    -e 'zizmor: ignore' \
    -- . ':!*.md' || true
}
