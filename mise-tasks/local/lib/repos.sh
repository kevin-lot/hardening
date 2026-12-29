# The projects of the control tower: the tables _.repos.<name> of mise.local.toml (decision 0006).
# A task sources it after common.sh.
# shellcheck shell=bash

# Hardening is always a project. Its code is in tools/, not at the root: no file there gives its
# languages.
readonly HARDENING_REPO="hardening"
readonly HARDENING_REPO_LANGUAGES="dart kotlin rust"
# The folder of mise.local.toml. The tests give another folder.
readonly REPOS_CONFIG_PATH="${HARDENING_REPOS_CONFIG:-${HARDENING_PATH}}"
# The clones of the projects that have no path on this computer.
readonly REPOS_CACHE_PATH="${XDG_CACHE_HOME:-${HOME}/.cache}/hardening/repos"

# The clone of a project without a path, at the last commit of its default branch. The clone
# belongs to Hardening: the task removes the changes that a check left in it.
cached_clone() {
  local clone_path="${REPOS_CACHE_PATH}/$1" url
  url="$(repo_value "$1" url)"
  if [[ -z "${url}" ]]; then
    fail "$1: no path and no url in mise.local.toml."
  fi
  if [[ ! -d "${clone_path}/.git" ]]; then
    mkdir -p "${REPOS_CACHE_PATH}"
    git clone --quiet -- "${url}" "${clone_path}" >&2 || fail "$1: git cannot clone ${url}."
  fi
  # The list can give a new url to a project.
  git -C "${clone_path}" remote set-url origin "${url}"
  git -C "${clone_path}" fetch --quiet origin || fail "$1: git cannot fetch ${url}."
  # check-repos runs this function where set -e does not stop it.
  git -C "${clone_path}" checkout --detach --force --quiet origin/HEAD \
    || fail "$1: git cannot move ${clone_path} to origin/HEAD."
  git -C "${clone_path}" clean -d --force --quiet || fail "$1: git cannot clean ${clone_path}."
  echo "${clone_path}"
}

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

# A path with ~ at its start, as a path of this computer.
expand_home() {
  if [[ "$1" == \~ || "$1" == \~/* ]]; then
    echo "${HOME}${1#\~}"
    return
  fi
  echo "$1"
}

# The names of the projects of the list, one on each line. Empty without a project.
listed_names() {
  repos_config '.repos // {} | keys | .[]' | LC_ALL=C sort
}

# The number of the open pull request of a branch in a project. Empty without one. A fork can have a
# branch with the same name: its pull request does not count. Without a url, gh would look in Hardening.
open_pull_request() {
  local url
  url="$(repo_value "$1" url)"
  if [[ -z "${url}" ]]; then
    fail "$1: no key url in mise.local.toml. The agents need it."
  fi
  gh pr list --head "$2" --jq '[.[] | select(.isCrossRepository | not)][0].number // empty' \
    --json isCrossRepository,number --repo "${url}" --state open
}

# The rules of the key allow of a project, on one line. Hardening has all the rules. A project without
# the key fails, and an unknown rule too: a wrong name would keep the rule off without a word.
project_allowed_rules() {
  local name="$1" rule rules
  if [[ "${name}" == "${HARDENING_REPO}" ]]; then
    rule_names
    return
  fi
  if [[ "$(NAME="${name}" repos_config '.repos[strenv(NAME)] | has("allow")')" != true ]]; then
    fail "${name}: no key allow in mise.local.toml. List the rules of the project. All the rules: $(rule_names)."
  fi
  rules="$(NAME="${name}" repos_config '.repos[strenv(NAME)].allow | join(" ")')" || return
  for rule in ${rules}; do
    if ! in_list "${rule}" "$(rule_names)"; then
      fail "${name}: the key allow in mise.local.toml has the unknown rule ${rule}. All the rules: $(rule_names)."
    fi
  done
  echo "${rules}"
}

# The languages of a project: the key languages, else the files of its folder.
project_languages() {
  local folder_path="$2" name="$1"
  if [[ "${name}" == "${HARDENING_REPO}" ]]; then
    echo "${HARDENING_REPO_LANGUAGES}"
    return
  fi
  if [[ "$(NAME="${name}" repos_config '.repos[strenv(NAME)] | has("languages")')" == true ]]; then
    NAME="${name}" repos_config '.repos[strenv(NAME)].languages | join(" ")'
    return
  fi
  detect_languages "${folder_path}"
}

# The folder of the checkout of a project, from the key path. Empty without the key. Hardening is
# the checkout that runs the task, so that a worktree of Hardening syncs itself.
repo_checkout() {
  local path
  if [[ "$1" == "${HARDENING_REPO}" ]]; then
    echo "${HARDENING_PATH}"
    return
  fi
  path="$(repo_value "$1" path)"
  if [[ -z "${path}" ]]; then
    return
  fi
  expand_home "${path}"
}

# The folder to check: the checkout of the project, else its clone in the cache.
repo_folder() {
  local checkout_path
  checkout_path="$(repo_checkout "$1")"
  if [[ -z "${checkout_path}" ]]; then
    cached_clone "$1"
    return
  fi
  if [[ ! -d "${checkout_path}" ]]; then
    fail "$1: ${checkout_path} is not a folder. Change the path in mise.local.toml."
  fi
  echo "${checkout_path}"
}

# The names of the projects and of Hardening, one on each line, in the order of the names. Fails
# without a project in the list. Take them in an assignment: set -e does not see the failure of a
# process substitution.
repo_names() {
  local names
  names="$(listed_names)"
  if [[ -z "${names}" ]]; then
    fail "No project in ${REPOS_CONFIG_PATH}/mise.local.toml. Add a table [_.repos.<name>]."
  fi
  printf '%s\n' "${HARDENING_REPO}" "${names}" | LC_ALL=C sort --unique
}

# A text key of a project, empty without the key.
repo_value() {
  NAME="$1" KEY="$2" repos_config '.repos[strenv(NAME)][strenv(KEY)] // ""'
}

# Whether the project has the copies of Hardening in its git: the key committed is true. Hardening
# commits its copies.
repo_commits_copies() {
  if [[ "$1" == "${HARDENING_REPO}" ]]; then
    return
  fi
  [[ "$(NAME="$1" repos_config '.repos[strenv(NAME)].committed == true')" == true ]]
}

# Whether local:check-repos checks the project: the key check is not false. Hardening has its own
# local:check: its tests and its tools hold the comments that turn a rule off, as text.
repo_is_checked() {
  if [[ "$1" == "${HARDENING_REPO}" ]]; then
    return 1
  fi
  [[ "$(NAME="$1" repos_config '.repos[strenv(NAME)].check == false')" != true ]]
}

# Runs a yq expression on the table _ of mise.local.toml, which mise does not read. Without the file,
# the table is empty.
repos_config() {
  local file="${REPOS_CONFIG_PATH}/mise.local.toml"
  if [[ ! -f "${file}" ]]; then
    file=/dev/null
  fi
  yq --input-format=toml --output-format=yaml "._ // {} | $1" "${file}"
}

# Fails when a project for the agents does not have one of the keys that they need. Without committed,
# the pull request of an agent would never have the copies.
require_agent_keys() {
  project_allowed_rules "$1" >/dev/null
  if ! repo_commits_copies "$1"; then
    fail "$1: no committed = true in mise.local.toml. The agents need it."
  fi
  if [[ -z "$(repo_value "$1" url)" ]]; then
    fail "$1: no key url in mise.local.toml. The agents need it."
  fi
  require_system_packages "$1"
}

# Fails when the list does not know the project. Hardening needs no list.
require_repo() {
  if [[ "$1" == "${HARDENING_REPO}" ]] || in_list "$1" "$(repo_names)"; then
    return
  fi
  fail "No project $1 in mise.local.toml. The projects: $(repo_names | paste --delimiters=' ' --serial)."
}

# Fails when a project for the agents has no key system-packages. An empty list says that the
# check of the project needs no system package: a forgotten key does not look like this.
require_system_packages() {
  if [[ "$(NAME="$1" repos_config '.repos[strenv(NAME)] | has("system-packages")')" == true ]]; then
    return
  fi
  fail "$1: no key system-packages in mise.local.toml. Give the Ubuntu packages of its check, or []."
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
