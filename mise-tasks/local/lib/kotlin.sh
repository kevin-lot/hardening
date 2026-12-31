# The Kotlin tool of Hardening: its rules and its layout.
# A task sources it after common.sh.
# shellcheck shell=bash

readonly KOTLIN_TOOL="${HARDENING_PATH}/tools/kotlin/hardening-kotlin.kt"

# The rules of the Kotlin tool that are active in the project, on one line: the file of each rule has its
# name and its marker.
active_kotlin_rules() {
  local active guideline rule_path
  local -a rules=()
  active="$(active_rules)"
  while IFS= read -r rule_path; do
    # The callers run this function in $(...), where set -e is off.
    guideline="$(rule_of_file "${rule_path}")" || return
    if in_list "${guideline}" "${active}"; then
      rules+=("$(sed --quiet 's/.*RuleName("\([a-z_]*\)").*/\1/p' "${rule_path}")")
    fi
  done < <(grep --files-with-matches --recursive 'RuleName("' "${HARDENING_PATH}/tools/kotlin/src" | LC_ALL=C sort)
  echo "${rules[*]}"
}

# The Kotlin files of the project that git does not ignore, one per line: the files given, else
# all, without the paths of HARDENING_KOTLIN_EXCLUDE, as `*/upstream/*`.
project_kotlin_files() {
  local excluded pattern
  local -a pathspecs=('*.kt' '*.kts')
  if (($# > 0)); then
    pathspecs=("$@")
  fi
  excluded="$(mise config get --file "${PROJECT_PATH}/mise.toml" env.HARDENING_KOTLIN_EXCLUDE 2>/dev/null || true)"
  # The patterns are for git, not for the shell.
  set -o noglob
  for pattern in ${excluded}; do
    pathspecs+=(":(exclude)${pattern}")
  done
  set +o noglob
  git -C "${PROJECT_PATH}" ls-files --cached --exclude-standard --others -- "${pathspecs[@]}" | grep --extended-regexp '\.kts?$' || true
}

# Runs the Kotlin tool from its sources: jbang builds it again only after a change. The arguments
# go to the tool: fix or check, then the files. Only the active rules run. The check fails when .editorconfig
# gives another width than the rule.
run_kotlin_tool() {
  local mode="$1" rules
  local -a options=()
  shift
  rules="$(active_kotlin_rules)"
  if [[ "${mode}" == check ]] && ! is_skipped line-width; then
    options=(--width="${LINE_WIDTH}")
  fi
  jbang --quiet "${KOTLIN_TOOL}" "${mode}" "--rules=${rules// /,}" "${options[@]}" "$@"
}
