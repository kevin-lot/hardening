# The Kotlin tool of Hardening: its rules, then the layout of ktfmt.
# A task sources it after common.sh.
# shellcheck shell=bash

readonly KOTLIN_TOOL="${HARDENING_PATH}/tools/kotlin/hardening-kotlin.kt"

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
  git -C "${PROJECT_PATH}" ls-files --cached --others --exclude-standard -- "${pathspecs[@]}" | grep --extended-regexp '\.kts?$' || true
}

# Runs the Kotlin tool from its sources: jbang builds it again only after a change. The arguments
# go to the tool: fix or check, then the files.
run_kotlin_tool() {
  jbang --quiet "${KOTLIN_TOOL}" "$@"
}
