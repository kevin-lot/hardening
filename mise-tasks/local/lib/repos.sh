# The projects of the control tower: the tables repos.<name> of repo.toml and repo.local.toml (decision
# 0006). A task sources it after common.sh.
# shellcheck shell=bash

# The folder of repo.local.toml. The tests and the agents give another folder.
readonly REPOS_CONFIG_PATH="${HARDENING_REPOS_CONFIG:-${HARDENING_PATH}}"

# The languages of the files at the root of the folder. Only the root counts: each Flutter app has
# Gradle files in its android/ folder, also without its own Kotlin code (decision 0006).
detect_languages() {
  local file folder_path="$1"
  local -a found=()
  if [[ -f "${folder_path}/Cargo.toml" ]]; then
    found+=(rust)
  fi
  if [[ -f "${folder_path}/pubspec.yaml" ]]; then
    found+=(dart)
  fi
  for file in settings.gradle.kts build.gradle.kts settings.gradle build.gradle; do
    if [[ -f "${folder_path}/${file}" ]]; then
      found+=(kotlin)
      break
    fi
  done
  printf '%s\n' "${found[@]}" | grep --invert-match '^$' | sort | paste --delimiters=' ' --serial || true
}

# A path of the list as a path of this computer: ~ is the home, and a relative path starts at Hardening.
expand_path() {
  if [[ "$1" == \~ || "$1" == \~/* ]]; then
    echo "${HOME}${1#\~}"
    return
  fi
  if [[ "$1" == /* ]]; then
    echo "$1"
    return
  fi
  realpath --canonicalize-missing --no-symlinks "${HARDENING_PATH}/$1"
}

# The name of Hardening in the list: the project whose folder is the checkout that runs the task.
hardening_name() {
  local name names
  names="$(repo_names)" || return
  for name in ${names}; do
    if [[ "$(repo_checkout "${name}")" == "${HARDENING_PATH}" ]]; then
      echo "${name}"
      return
    fi
  done
  fail "repo.toml has no project with path = \".\"."
}

# The folder of the project in each other worktree of its checkout, one on each line. It skips a folder
# that is not a valid worktree, and a worktree that is another project of the list.
other_worktrees() {
  local folder_path="$1" git_path line listed name names path prefix root_path worktrees
  git_path="$(git -C "${folder_path}" rev-parse --path-format=absolute --git-common-dir)"
  prefix="$(git -C "${folder_path}" rev-parse --show-prefix)"
  root_path="$(git -C "${folder_path}" rev-parse --show-toplevel)"
  worktrees="$(git -C "${folder_path}" worktree list --porcelain)"
  names="$(repo_names)"
  listed="$(while IFS= read -r name; do
    realpath --canonicalize-missing "$(repo_checkout "${name}")/"
  done <<<"${names}")"
  while IFS= read -r line; do
    path="${line#worktree }"
    if [[ "${path}" == "${line}" || "${path}" == "${root_path}" ]]; then
      continue
    fi
    # Another repository can have the folder of a removed worktree.
    if [[ "$(git -C "${path}/${prefix}" rev-parse --path-format=absolute --show-toplevel --git-common-dir 2>/dev/null)" != "${path}"$'\n'"${git_path}" ]]; then
      continue
    fi
    path="${path}${prefix:+/${prefix%/}}"
    if ! grep --fixed-strings --line-regexp --quiet -- "${path}" <<<"${listed}"; then
      echo "${path}"
    fi
  done <<<"${worktrees}"
}

# The rules of the key allow of a project, on one line. A project without the key fails, and an unknown
# rule too: a wrong name would keep the rule off without a word.
project_allowed_rules() {
  local name="$1" rule rules
  if [[ "$(NAME="${name}" repos_config '.repos[strenv(NAME)] | has("allow")')" != true ]]; then
    fail "${name}: no key allow in repo.local.toml. List the rules of the project. All the rules: $(rule_names)."
  fi
  rules="$(NAME="${name}" repos_config '.repos[strenv(NAME)].allow | join(" ")')" || return
  for rule in ${rules}; do
    if ! in_list "${rule}" "$(rule_names)"; then
      fail "${name}: the key allow in repo.local.toml has the unknown rule ${rule}. All the rules: $(rule_names)."
    fi
  done
  echo "${rules}"
}

# The languages of a project: the key languages, else the files of its folder.
project_languages() {
  local folder_path="$2" name="$1"
  if [[ "$(NAME="${name}" repos_config '.repos[strenv(NAME)] | has("languages")')" == true ]]; then
    NAME="${name}" repos_config '.repos[strenv(NAME)].languages | join(" ")'
    return
  fi
  detect_languages "${folder_path}"
}

# The folder of the checkout of a project, from the key path. Empty without the key. The path of Hardening
# is ".": a worktree of Hardening syncs itself.
repo_checkout() {
  local path
  path="$(repo_value "$1" path)"
  if [[ -z "${path}" ]]; then
    return
  fi
  expand_path "${path}"
}

# The folder of the checkout of a project. Fails when it is not on this computer.
repo_folder() {
  local checkout_path
  checkout_path="$(repo_checkout "$1")"
  if [[ -z "${checkout_path}" || ! -d "${checkout_path}" ]]; then
    fail "$1: no checkout on this computer. Give its path in repo.local.toml."
  fi
  echo "${checkout_path}"
}

# The names of the projects, one on each line, in the order of the names. Take them in an assignment:
# set -e does not see the failure of a process substitution.
repo_names() {
  repos_config '.repos // {} | keys | .[]' | LC_ALL=C sort
}

# A text key of a project, empty without the key.
repo_value() {
  NAME="$1" KEY="$2" repos_config '.repos[strenv(NAME)][strenv(KEY)] // ""'
}

# Whether the project has the copies of Hardening in its git: the key committed is true.
repo_commits_copies() {
  [[ "$(NAME="$1" repos_config '.repos[strenv(NAME)].committed == true')" == true ]]
}

# Whether local:check-rules-on-target checks the project: the key check is not false.
repo_is_checked() {
  [[ "$(NAME="$1" repos_config '.repos[strenv(NAME)].check == false')" != true ]]
}

# Runs a yq expression on repo.toml and repo.local.toml together: a key of the second replaces the same
# key of the first. Git ignores the second: each computer has its own.
repos_config() {
  local -a files=("${HARDENING_PATH}/repo.toml")
  if [[ -f "${REPOS_CONFIG_PATH}/repo.local.toml" ]]; then
    files+=("${REPOS_CONFIG_PATH}/repo.local.toml")
  fi
  yq eval-all --input-format=toml --output-format=yaml ". as \$file ireduce ({}; . * \$file) | $1" "${files[@]}"
}

# Fails when the list does not know the project.
require_repo() {
  local names
  names="$(repo_names)" || return
  if in_list "$1" "${names}"; then
    return
  fi
  fail "No project \"$1\" in repo.local.toml. The projects: $(paste --delimiters=' ' --serial <<<"${names}")."
}

# The folder of a worktree of the checkout: the worktree with this path, folder name or branch.
worktree_folder() {
  local branch="" checkout_path="$1" line path="" wanted="$2" wanted_path="$2"
  if [[ -d "${wanted}" ]]; then
    wanted_path="$(realpath "${wanted}")"
  fi
  while IFS= read -r line; do
    case "${line}" in
    "worktree "*) path="${line#worktree }" ;;
    "branch refs/heads/"*) branch="${line#branch refs/heads/}" ;;
    "")
      if [[ "${path}" == "${wanted_path}" || "${path##*/}" == "${wanted}" || "${branch}" == "${wanted}" ]]; then
        echo "${path}"
        return
      fi
      branch=""
      path=""
      ;;
    esac
  done < <(git -C "${checkout_path}" worktree list --porcelain && echo)
  fail "No worktree ${wanted} in ${checkout_path}. See git worktree list."
}
