# The shell scripts of the project (rule shell).
# A task sources it after common.sh.
# shellcheck shell=bash

# Runs shellcheck and shfmt, and checks the place of main and the options in the shell scripts (rule
# shell).
# hardening-rule: shell
check_shell() {
  local file found
  local -a files=()
  while IFS= read -d '' -r file; do
    files+=("${file}")
  done < <(shell_scripts)
  if ((${#files[@]} == 0)); then
    return
  fi
  if ! (cd "${PROJECT_PATH}" && shellcheck --external-sources "${files[@]}"); then
    fail "shellcheck reports a problem in a shell script (rule shell)."
  fi
  if ! (cd "${PROJECT_PATH}" && run_shfmt --diff "${files[@]}"); then
    fail "A shell script is not in the format of shfmt. Run mise run local:apply-rules-to-target in Hardening (rule shell)."
  fi
  found="$(cd "${PROJECT_PATH}" && shell_layout_findings "${files[@]}")"
  if [[ -n "${found}" ]]; then
    fail "main is not at the end of a shell script (rule shell):"$'\n'"${found}"
  fi
  found="$(cd "${PROJECT_PATH}" && shell_option_findings "${files[@]}")"
  if [[ -z "${found}" ]]; then
    return
  fi
  fail "An option is short, or the options are not in alphabetical order (rule shell):"$'\n'"${found}"
}

# A shell script: the extension .sh or .bash, or a shebang of bash or sh.
is_shell_script() {
  if [[ ! -f "$1" ]]; then
    return 1
  fi
  case "$1" in
  *.bash | *.sh) return 0 ;;
  esac
  head --lines=1 "$1" | grep --extended-regexp --quiet '^#!.*[/ ](ba)?sh([[:space:]]|$)'
}

# shfmt with the format of the shell scripts (rule shell). With options, shfmt
# does not read .editorconfig.
run_shfmt() {
  shfmt --binary-next-line --indent=2 "$@"
}

# A script with a main: main is the last function, and main "$@" is the last line.
shell_layout_findings() {
  awk '
    FNR == 1 { if (NR > 1) report(); file = FILENAME; has_main = 0; last_function = ""; last_line = "" }
    /^(function[[:space:]]+)?[A-Za-z_][A-Za-z0-9_:-]*[[:space:]]*\(\)/ {
      name = $0
      sub(/^function[[:space:]]+/, "", name)
      sub(/[[:space:]]*\(.*/, "", name)
      last_function = name
      if (name == "main") has_main = 1
    }
    !/^[[:space:]]*(#|$)/ { last_line = $0 }
    END { if (NR > 0) report() }
    function report() {
      if (!has_main) return
      if (last_function != "main") printf "  %s: `%s` comes after `main`: main is the last function\n", file, last_function
      if (last_line != "main \"$@\"") printf "  %s: the last line is not `main \"$@\"`\n", file
    }
  ' "$@"
}

# The short options that have a long form, and the options that are not in alphabetical order. A
# comment options-check: keep above a command keeps its options.
shell_option_findings() {
  local file
  for file in "$@"; do
    shell_words "${file}"
  done | awk -f "${HARDENING_PATH}/mise-tasks/local/lib/shell-options.awk"
}

# The commands of a script, one on each line: the file, the line, then the words. A word that does not
# start with a literal text is empty.
shell_words() {
  local tree
  tree="$(shfmt --to-json <"$1")"
  FILE="$1" yq --input-format=json --output-format=tsv '
    [.. | select(tag == "!!map" and .Type == "CallExpr" and .Args)
      | [strenv(FILE), .Pos.Line, (.Args[].Parts[0] | (select(.Type == "Lit") | .Value) // "")]]' <<<"${tree}"
}

# The shell scripts in git, without the generated files, the Gradle wrapper,
# which Gradle writes, and the folders of HARDENING_SHELL_EXCLUDE. The names
# end with a NUL.
shell_scripts() {
  local excluded file folder
  local -a pathspecs=(.)
  excluded="$(mise config get --file "${PROJECT_PATH}/mise.toml" env.HARDENING_SHELL_EXCLUDE 2>/dev/null || true)"
  for folder in ${excluded}; do
    pathspecs+=(":(exclude)${folder}")
  done
  while IFS= read -d '' -r file; do
    if [[ "${file##*/}" == gradlew ]]; then
      continue
    fi
    if is_shell_script "${PROJECT_PATH}/${file}" && ! is_generated "${PROJECT_PATH}/${file}"; then
      printf '%s\0' "${file}"
    fi
  done < <(git -C "${PROJECT_PATH}" ls-files -z -- "${pathspecs[@]}")
}
