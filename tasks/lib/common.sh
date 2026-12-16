# The code that more than one subject uses. Each task sources this file first, then
# the files of tasks/lib that it needs. They are not executable: mise shows no task for them.
# shellcheck shell=bash

readonly BEGIN_MARK=">>> hardening"
readonly END_MARK="<<< hardening"
# The real folder of Hardening: the parent of tasks/lib.
HARDENING_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
readonly HARDENING_PATH
readonly HARDENING_URL="https://github.com/kevin-lot/hardening.git"
readonly PROJECT_PATH="${MISE_PROJECT_ROOT:-${PWD}}"
# A mark line: a comment of the format around the mark, with any indent.
readonly BEGIN_REGEX="^[[:space:]]*(#|<!--) ${BEGIN_MARK}( -->)?[[:space:]]*\$"
# dart.sh and kotlin.sh use it.
# shellcheck disable=SC2034
readonly END_REGEX="^[[:space:]]*(#|<!--) ${END_MARK}( -->)?[[:space:]]*\$"

# Fails when the marks of the managed block of the file are not in pairs: the write of the block
# would remove the lines of the project after it. A missing file passes.
check_block_pairs() {
  local file_path="$1"
  if [[ ! -f "${file_path}" ]]; then
    return
  fi
  if awk -v begin="${BEGIN_REGEX}" -v end="${END_REGEX}" '
    $0 ~ begin { if (on) bad = 1; on = 1 }
    $0 ~ end { if (!on) bad = 1; on = 0 }
    END { exit (bad || on) }
  ' "${file_path}"; then
    return
  fi
  fail "The marks of the managed block of ${file_path##*/} are not in pairs. Each \"${BEGIN_MARK}\" needs its \"${END_MARK}\"."
}

fail() {
  echo "hardening: $1" >&2
  exit 1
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

# Whether a tool wrote the file: a mark in its first 10 lines, as the
# rules of the tools find it. Not a pipe: grep stops at the mark, and pipefail
# would give the SIGPIPE of head when the 10 lines are long.
is_generated() {
  grep --extended-regexp --quiet '(//|#).*(GENERATED|DO NOT (EDIT|MODIFY))' <(head -n 10 "$1")
}

# Whether HARDENING_SKIP, in the [env] of mise.toml, has the rule. The
# file is read, not the environment.
is_skipped() {
  in_list "$1" "$(mise config get --file "${PROJECT_PATH}/mise.toml" env.HARDENING_SKIP 2>/dev/null || true)"
}

# The languages of the project. The tasks of the control tower give them in HARDENING_LANGUAGES,
# also when it is empty. Else they are the task folders of Hardening that the project includes, for
# example tasks-dart. An include is a git:: URL, with a ref to test a branch, or the path of a local
# Hardening in mise.local.toml.
languages() {
  local include
  if [[ -n "${HARDENING_LANGUAGES+set}" ]]; then
    echo "${HARDENING_LANGUAGES}"
    return
  fi
  while IFS= read -r include; do
    include="${include%\"}"
    include="${include#\"}"
    if [[ "${include}" =~ ^git::"${HARDENING_URL}"//tasks-([a-z]+)(\?ref=.+)?$ ]]; then
      echo "${BASH_REMATCH[1]}"
      continue
    fi
    if [[ "$(realpath --canonicalize-missing "${include}")" =~ ^"${HARDENING_PATH}"/tasks-([a-z]+)$ ]]; then
      echo "${BASH_REMATCH[1]}"
    fi
  done < <(cd "${PROJECT_PATH}" && mise config get task_config.includes 2>/dev/null | grep --extended-regexp --only-matching '"[^"]*"') \
    | sort --unique | paste --serial --delimiters=' '
}

# Moves a clone to the last commit of its branch. Fails when the clone
# does not move: it is up to date, or the remote is not available.
pull_clone() {
  local clone_path="$1"
  if ! git -C "${clone_path}" fetch --quiet origin; then
    echo "hardening: ${clone_path}: the remote is not available. The tasks use the commit $(git -C "${clone_path}" rev-parse --short HEAD)." >&2
    return 1
  fi
  if [[ "$(git -C "${clone_path}" rev-parse HEAD)" == "$(git -C "${clone_path}" rev-parse '@{upstream}')" ]]; then
    return 1
  fi
  git -C "${clone_path}" merge --ff-only --quiet '@{upstream}'
}

# Removes the managed block of the file, and the blank lines that it leaves. A file that becomes
# empty goes away.
remove_block() {
  local file_path="$1" tmp_path
  if [[ ! -f "${file_path}" ]]; then
    return
  fi
  tmp_path="$(mktemp)"
  awk -v begin="${BEGIN_REGEX}" -v end="${END_REGEX}" '
    $0 ~ begin { skip = 1; next }
    skip && $0 ~ end { skip = 0; after = 1; next }
    skip { next }
    /^[[:space:]]*$/ {
      if (!after && printed) blanks = blanks "\n"
      next
    }
    { after = 0; printed = 1; printf "%s%s\n", blanks, $0; blanks = "" }
  ' "${file_path}" >"${tmp_path}"
  replace_content "${file_path}" "${tmp_path}"
  if [[ ! -s "${file_path}" ]]; then
    rm -f "${file_path}"
  fi
}

# Gives a file the content of a temporary file, and removes this one. The file
# keeps its mode: mktemp makes a file that only its owner can read.
replace_content() {
  local file_path="$1" tmp_path="$2"
  cat "${tmp_path}" >"${file_path}"
  rm -f "${tmp_path}"
}

# Stops on a computer: GitHub makes each release.
require_ci() {
  if [[ "${CI:-}" == "true" ]]; then
    return
  fi
  fail "This task runs only in the CI, not on a computer."
}

# Stops in the CI: the task changes files, and only a person runs it.
require_local() {
  if [[ "${CI:-}" != "true" ]]; then
    return
  fi
  fail "This task runs only on a computer, not in the CI."
}

# Runs a task of a language: with mise when the project includes its folder, else from its file
# (the control tower). The files are the files to fix, when there are some.
run_language_task() {
  local language="$1" task="$2"
  shift 2
  if [[ -n "${HARDENING_LANGUAGES+set}" ]]; then
    run_task "${PROJECT_PATH}" "${HARDENING_PATH}/tasks-${language}/hardening/${language}/${task}" "$@"
    return
  fi
  if (($# == 0)); then
    mise run "hardening:${language}:${task}"
    return
  fi
  mise run "hardening:${language}:${task}" -- "$@"
}

# Runs a task of Hardening from its file in the folder of a project, with the tools of its
# #MISE tools= header and the tools of the project. The project does not need to include its folder.
run_task() {
  local project_path="$1" task_path="$2"
  local -a tools=()
  shift 2
  read -r -a tools <<<"$(task_tools "${task_path}")"
  MISE_PROJECT_ROOT="${project_path}" mise --cd "${project_path}" exec "${tools[@]}" -- "${task_path}" "$@"
}

# The tools of the #MISE tools= header of a task, as tool@version.
task_tools() {
  sed --quiet 's/^#MISE tools={\(.*\)}$/\1/p' "$1" \
    | grep --extended-regexp --only-matching '[a-z0-9_-]+="[^"]*"' \
    | sed 's/="/@/; s/"$//' | paste --serial --delimiters=' '
}

# mise does not update the clone of a git include, so the tasks do it, once
# for each command. After a pull, the task runs again with the new code.
update_clone() {
  if [[ -n "${HARDENING_UPDATED:-}" || "${HARDENING_PATH}" != */remote-git-tasks-cache/* ]]; then
    return
  fi
  export HARDENING_UPDATED=1
  if ! pull_clone "${HARDENING_PATH}"; then
    return
  fi
  echo "hardening: Hardening moved to $(git -C "${HARDENING_PATH}" rev-parse --short HEAD)." >&2
  exec "$0" "$@"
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
