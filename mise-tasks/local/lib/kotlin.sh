# The Kotlin programs of Hardening: the rules and the layout.
# A task sources it after common.sh.
# shellcheck shell=bash

# The rules of the Kotlin programs that are active in the project, on one line: the file of each rule has its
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

# Corrects the files given with the rules.
apply_kotlin_rules() {
  run_kotlin_program apply-kotlin-rules "$@"
}

# Checks the layout of the files given.
check_kotlin_format() {
  if is_skipped kotlin-layout; then
    return
  fi
  run_kotlin_program format-kotlin --check "$@"
}

# Checks the rules in the files given. It fails when .editorconfig gives another width than the rule.
check_kotlin_rules() {
  local -a options=()
  if ! is_skipped line-width; then
    options=(--width="${LINE_WIDTH}")
  fi
  run_kotlin_program check-kotlin-rules "${options[@]}" "$@"
}

# Writes the files given in the layout of Hardening.
format_kotlin() {
  if is_skipped kotlin-layout; then
    return
  fi
  run_kotlin_program format-kotlin "$@"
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

# Runs a program of tools/kotlin from its sources, with the active rules only: jbang builds it again only after a
# change. The arguments are the program, then its options and the files.
run_kotlin_program() {
  local program="$1" rules
  shift
  # A caller can run this function with `||`, where set -e is off: an empty list would check nothing.
  rules="$(active_kotlin_rules)" || return
  jbang --quiet "${HARDENING_PATH}/tools/kotlin/${program}.kt" "--rules=${rules// /,}" "$@"
}
