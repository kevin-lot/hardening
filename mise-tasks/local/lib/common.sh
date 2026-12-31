# The code that more than one subject uses. Each task of mise-tasks sources this file first, then
# the files of mise-tasks/local/lib that it needs. They are not executable: mise shows no task for
# them.
# shellcheck shell=bash

readonly BEGIN_MARK=">>> hardening"
readonly END_MARK="<<< hardening"
# The real folder of Hardening: the parent of mise-tasks/local/lib.
HARDENING_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
readonly HARDENING_PATH
# PROJECT_PATH and fail: the copied tasks need them too.
# shellcheck source=mise-tasks-export/generated/lib/base.sh
source "${HARDENING_PATH}/mise-tasks-export/generated/lib/base.sh"
# A mark line: a comment of the format around the mark, with any indent.
readonly BEGIN_REGEX="^[[:space:]]*(#|<!--) ${BEGIN_MARK}( -->)?[[:space:]]*\$"
# dart.sh and kotlin.sh use it.
# shellcheck disable=SC2034
readonly END_REGEX="^[[:space:]]*(#|<!--) ${END_MARK}( -->)?[[:space:]]*\$"
# The most characters of a line (rule line-width). dart.sh, kotlin.sh and rust.sh use it.
# shellcheck disable=SC2034
readonly LINE_WIDTH=120
# The rules of the prompt apply-guidelines-generated. repos.sh and sync.sh use it.
# shellcheck disable=SC2034
readonly SYNC_RULES_SOURCE="prompts-export/apply-guidelines-generated/rules"

# The rules that the project allows and does not turn off, on one line: the checks and the fixes of
# these rules run.
active_rules() {
  local rule skipped
  local -a rules=()
  skipped="$(turned_off_rules)"
  for rule in $(rule_names); do
    if is_allowed "${rule}" && ! in_list "${rule}" "${skipped}"; then
      rules+=("${rule}")
    fi
  done
  echo "${rules[*]}"
}

# Whether the file has a managed block.
has_block() {
  grep --extended-regexp --quiet -- "${BEGIN_REGEX}" "$1" 2>/dev/null
}

# Whether the language is in the languages of the project.
has_language() {
  in_list "$1" "$(languages)"
}

in_list() {
  local item
  for item in $2; do
    if [[ "${item}" == "$1" ]]; then
      return 0
    fi
  done
  return 1
}

# Whether the key allow of the project has the rule: the tasks of the control tower give its rules in
# HARDENING_ALLOWED_RULES. Without it, for Hardening, each rule is allowed.
is_allowed() {
  if [[ -z "${HARDENING_ALLOWED_RULES+set}" ]]; then
    return
  fi
  in_list "$1" "${HARDENING_ALLOWED_RULES}"
}

# Whether a tool wrote the file: a mark in its first 10 lines, as the
# rules of the tools find it. Not a pipe: grep stops at the mark, and pipefail
# would give the SIGPIPE of head when the 10 lines are long.
is_generated() {
  grep --extended-regexp --quiet '(//|#).*(GENERATED|DO NOT (EDIT|MODIFY))' <(head --lines=10 "$1")
}

# Whether the rule is off: the project does not allow it, or turns it off.
is_skipped() {
  if ! is_allowed "$1"; then
    return
  fi
  in_list "$1" "$(turned_off_rules)"
}

# The languages of the project: the tasks of the control tower give them in HARDENING_LANGUAGES.
# Without it, the project has no language.
languages() {
  echo "${HARDENING_LANGUAGES:-}"
}

# The first of the files given that is in a folder or in a folder above it, in the project. Empty without one.
nearest_file() {
  local folder_path="${1%/}" name
  shift
  while true; do
    for name in "$@"; do
      if [[ -f "${folder_path}/${name}" ]]; then
        echo "${folder_path}/${name}"
        return
      fi
    done
    if [[ "${folder_path}" == "${PROJECT_PATH}" ]]; then
      return
    fi
    folder_path="${folder_path%/*}"
  done
}

# The folders of the project that hold the manifest given, for example Cargo.toml, without those inside
# another one: it is their workspace. The code of a project can be in subfolders only. It skips the
# manifests of git that are not on the disk.
package_folders() {
  local file folder last=""
  # The sort is on the folders: the path apps/pubspec.yaml comes before pubspec.yaml.
  while IFS= read -r folder; do
    if [[ -z "${last}" || "${folder}" != "${last}"* ]]; then
      echo "${folder}"
      last="${folder}"
    fi
  done < <(
    while IFS= read -d '' -r file; do
      if [[ -f "${PROJECT_PATH}/${file}" ]]; then
        echo "${PROJECT_PATH}/${file%"$1"}"
      fi
    done < <(git -C "${PROJECT_PATH}" ls-files -z -- ":(glob)**/$1") | LC_ALL=C sort
  )
}

# Gives a file the content of a temporary file, and removes this one. The file
# keeps its mode: mktemp makes a file that only its owner can read.
replace_content() {
  local file_path="$1" tmp_path="$2"
  cat "${tmp_path}" >"${file_path}"
  rm -f "${tmp_path}"
}

# Stops when the languages of the project are not known: the tasks of the control tower give them in
# HARDENING_LANGUAGES, also when it is empty.
require_languages() {
  if [[ -n "${HARDENING_LANGUAGES+set}" ]]; then
    return
  fi
  fail "HARDENING_LANGUAGES is not set. Run the task on a project from Hardening: mise run local:check-rules-on-target or local:apply-rules-to-target."
}

# Stops in the CI: only a person runs the task.
require_local() {
  if [[ "${CI:-}" != "true" ]]; then
    return
  fi
  fail "This task runs only on a computer, not in the CI."
}

# The rule of a file of a tool or of a copied task, from its marker. A file without one fails: it would
# go to each project.
rule_of_file() {
  local rule
  rule="$(sed --quiet --regexp-extended 's,^(//|#) hardening-rule: ,,p' "$1")"
  if [[ -z "${rule}" ]]; then
    fail "$1 has no line // hardening-rule: <id> or # hardening-rule: <id>."
  fi
  echo "${rule}"
}

# The names of all the rules, on one line.
rule_names() {
  local rule_path
  local -a names=()
  for rule_path in "${HARDENING_PATH}/${SYNC_RULES_SOURCE}"/*.md; do
    rule_path="${rule_path##*/}"
    names+=("${rule_path%.md}")
  done
  echo "${names[*]}"
}

# Runs a task of a language from its file, in the folder of the project. The files are the files to
# fix, when there are some.
run_language_task() {
  local language="$1" task="$2"
  shift 2
  run_task "${PROJECT_PATH}" "${HARDENING_PATH}/mise-tasks/local/hardening/${language}/${task}" "$@"
}

# Runs a task of Hardening from its file in the folder of a project, with the tools of its
# #MISE tools= header and the tools of the project. The project does not need to include its folder.
run_task() {
  local project_path="$1" task_path="$2"
  local -a tools=()
  shift 2
  read -a tools -r <<<"$(task_tools "${task_path}")"
  # The lock file of the project does not have the tools of Hardening: with MISE_LOCKED, mise does not
  # find them. The header gives their exact versions.
  MISE_LOCKED=0 MISE_PROJECT_ROOT="${project_path}" mise --cd "${project_path}" exec "${tools[@]}" -- "${task_path}" "$@"
}

# The tools of the #MISE tools= header of a task, as tool@version.
task_tools() {
  sed --quiet 's/^#MISE tools={\(.*\)}$/\1/p' "$1" \
    | grep --extended-regexp --only-matching '[a-z0-9_-]+="[^"]*"' \
    | sed 's/="/@/; s/"$//' | paste --delimiters=' ' --serial
}

# The rules of HARDENING_SKIP, in the [env] of mise.toml: this file is read, not its environment.
turned_off_rules() {
  mise config get --file "${PROJECT_PATH}/mise.toml" env.HARDENING_SKIP 2>/dev/null || true
}

# The workflows in git. The names end with a NUL.
workflow_files() {
  git -C "${PROJECT_PATH}" ls-files -z -- '.github/workflows/*.yml' '.github/workflows/*.yaml'
}

# The file to change for a workflow file: itself, or the source of a gh aw
# lock file. Nothing for another generated file. The source must be in git,
# as in the CI.
workflow_source() {
  local file="$1"
  local source="${file%.lock.yml}.md"
  if [[ "${file}" == *.lock.yml ]] \
    && git -C "${PROJECT_PATH}" ls-files --error-unmatch -- ":(literal)${source}" >/dev/null 2>&1; then
    echo "${source}"
    return
  fi
  if ! is_generated "${PROJECT_PATH}/${file}"; then
    echo "${file}"
  fi
}
