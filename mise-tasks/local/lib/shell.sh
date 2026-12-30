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

# Checks the options in the run steps of the workflows and of the actions (rule shell). actionlint gives
# their scripts to shellcheck.
# hardening-rule: shell
check_workflow_options() {
  local file found scripts_path step_path
  scripts_path="$(mktemp --directory)"
  # A subshell: its trap removes the folder also after a failure.
  (
    trap 'rm -rf "${scripts_path}"' EXIT
    while IFS= read -d '' -r file; do
      write_step_scripts "${file}" "${scripts_path}" || fail "${file}: yq cannot read this file (rule shell)."
    done < <(workflow_step_files)
    # Each step has its folder: the end of a script cannot change the next one.
    found="$(
      while IFS= read -d '' -r step_path; do
        cd "${step_path}"
        file="$(find . -type f -printf '%P')"
        if ! shfmt --to-json <"${file}" >/dev/null; then
          fail "${file}: shfmt cannot read a run step. Correct it, or give the key shell to a step that is not in bash or sh (rule shell)."
        fi
        shell_option_findings "${file}"
      done < <(find "${scripts_path}" -mindepth 1 -maxdepth 1 -type d -print0 | sort --version-sort --zero-terminated)
    )" || exit 1
    if [[ -n "${found}" ]]; then
      fail "An option of a run step is short, or the options are not in alphabetical order (rule shell):"$'\n'"${found}"
    fi
  )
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

# The folder of the next step in the folder given: the number of the folders that it has.
next_step_path() {
  local count
  count="$(find "$1" -mindepth 1 -maxdepth 1 -type d -printf '.\n' | wc --lines)"
  echo "$1/${count}"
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

# The files in git with run steps that a person writes: the workflows, their sources for gh aw, and the
# actions. The names end with a NUL.
workflow_step_files() {
  local file
  while IFS= read -d '' -r file; do
    if [[ ! -f "${PROJECT_PATH}/${file}" ]] || is_generated "${PROJECT_PATH}/${file}"; then
      continue
    fi
    # A Markdown file without a front matter is a doc.
    if [[ "${file}" == *.md && "$(head --lines=1 "${PROJECT_PATH}/${file}")" != --- ]]; then
      continue
    fi
    printf '%s\0' "${file}"
  done < <(git -C "${PROJECT_PATH}" ls-files -z -- '.github/workflows/*.md' '.github/workflows/*.yaml' \
    '.github/workflows/*.yml' ':(glob).github/actions/**/action.yaml' ':(glob).github/actions/**/action.yml')
}

# Writes each run step in bash or sh of the file as a script: <folder>/<number>/<file>. Each command keeps
# its line in the file, but a folded text (`run: >`) is on its first line. An expression of GitHub becomes
# a variable.
write_step_scripts() {
  local file="$1" line row scripts_path="$2" step step_path style text
  local -a front_matter=()
  if [[ "${file}" == *.md ]]; then
    front_matter=(--front-matter=extract)
  fi
  # A pipe, not a process substitution: the function fails when yq cannot read the file.
  # The dollars are text for yq, not variables of this script.
  # shellcheck disable=SC2016
  yq "${front_matter[@]}" --nul-output '(.defaults.run.shell // "") as $workflow_shell
    | (.jobs[], del(.jobs))
    | (."runs-on" // "" | @json | downcase | test("windows")) as $on_windows
    | (.defaults.run.shell // $workflow_shell) as $job_shell
    | .. | select(tag == "!!seq" and (key | tostring | test("steps$"))) | .[] | select(tag == "!!map" and has("run"))
    | select((.run | tag) == "!!str")
    | select((.shell // $job_shell | test("^(ba)?sh( |$)")) or ((.shell // $job_shell) == "" and ($on_windows | not)))
    | (.run | line) + " " + (.run | style) + "\n" + (.run | sub("(?s)[$][{][{].*?[}][}]", "$${EXPRESSION}"))' \
    "${PROJECT_PATH}/${file}" \
    | while IFS= read -d '' -r step; do
      read -r line style <<<"${step%%$'\n'*}"
      text="${step#*$'\n'}"
      # The text starts below the key.
      if [[ "${style}" == literal || "${style}" == folded ]]; then
        line=$((line + 1))
      fi
      step_path="$(next_step_path "${scripts_path}")/${file}"
      mkdir -p "$(dirname "${step_path}")"
      for ((row = 1; row < line; row++)); do
        echo
      done >"${step_path}"
      printf '%s\n' "${text}" >>"${step_path}"
    done
}
