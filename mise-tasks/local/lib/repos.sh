# The projects of the control tower: repo.toml, with the keys of repo.local.toml over it
# (decision 0006). A task sources it after common.sh.
# shellcheck shell=bash

# The name of Hardening in repo.toml.
readonly HARDENING_REPO="hardening"
# The folder of repo.toml and repo.local.toml. The tests give another folder.
readonly REPOS_CONFIG_PATH="${HARDENING_REPOS_CONFIG:-${HARDENING_PATH}}"
# The clones of the projects that have no path on this computer.
readonly REPOS_CACHE_PATH="${XDG_CACHE_HOME:-${HOME}/.cache}/hardening/repos"

# The clone of a project without a path, at the last commit of its default branch. The clone
# belongs to Hardening: the task removes the changes that a check left in it.
cached_clone() {
  local clone_path="${REPOS_CACHE_PATH}/$1" url
  url="$(repo_value "$1" url)"
  if [[ -z "${url}" ]]; then
    fail "$1: no path in repo.local.toml, and no url in repo.toml."
  fi
  if [[ ! -d "${clone_path}/.git" ]]; then
    mkdir -p "${REPOS_CACHE_PATH}"
    git clone --quiet -- "${url}" "${clone_path}" >&2 || fail "$1: git cannot clone ${url}."
  fi
  # repo.toml can give a new url to a project.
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

# The number of the open pull request of a branch in a project. Empty without one. A fork can have a
# branch with the same name: its pull request does not count.
open_pull_request() {
  gh pr list --head "$2" --json isCrossRepository,number --repo "$(repo_value "$1" url)" --state open \
    --jq '[.[] | select(.isCrossRepository | not)][0].number // empty'
}

# The languages of a project: the key languages, else the files of its folder. Without a name, the
# folder of a checkout that repo.toml does not know.
project_languages() {
  local folder_path="$2" name="$1"
  if [[ -n "${name}" ]] && [[ "$(NAME="${name}" repos_config '.repos[strenv(NAME)] | has("languages")')" == true ]]; then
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
    fail "$1: ${checkout_path} is not a folder. Change the path in repo.local.toml."
  fi
  echo "${checkout_path}"
}

# The names of the projects, one on each line, in the order of the names. Fails without a project.
# Take them in an assignment: set -e does not see the failure of a process substitution.
repo_names() {
  local names
  names="$(repos_config '.repos // {} | keys | .[]' | LC_ALL=C sort)"
  if [[ -z "${names}" ]]; then
    fail "No project in ${REPOS_CONFIG_PATH}/repo.toml."
  fi
  echo "${names}"
}

# The project of a checkout or of one of its worktrees: the project whose path has the same git
# folder. Empty when repo.toml does not know it.
repo_of_folder() {
  local checkout_path common name names
  common="$(git -C "$1" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" \
    || fail "$1 is not in a git repository."
  names="$(repo_names)"
  for name in ${names}; do
    checkout_path="$(repo_checkout "${name}")"
    if [[ -n "${checkout_path}" && -d "${checkout_path}" ]] \
      && [[ "$(git -C "${checkout_path}" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" == "${common}" ]]; then
      echo "${name}"
      return
    fi
  done
}

# A text key of a project, empty without the key.
repo_value() {
  NAME="$1" KEY="$2" repos_config '.repos[strenv(NAME)][strenv(KEY)] // ""'
}

# Whether local:check-repos checks the project: the key check is not false.
repo_is_checked() {
  [[ "$(NAME="$1" repos_config '.repos[strenv(NAME)].check == false')" != true ]]
}

# Runs a yq expression on repo.toml, with the keys of repo.local.toml over it.
repos_config() {
  local file
  local -a files=()
  for file in repo.toml repo.local.toml; do
    if [[ -f "${REPOS_CONFIG_PATH}/${file}" ]]; then
      files+=("${REPOS_CONFIG_PATH}/${file}")
    fi
  done
  if ((${#files[@]} == 0)); then
    fail "No repo.toml in ${REPOS_CONFIG_PATH}."
  fi
  yq eval-all --input-format=toml --output-format=yaml \
    ". as \$file ireduce ({}; . * \$file) | $1" "${files[@]}"
}

# Fails when repo.toml does not know the project.
require_repo() {
  if in_list "$1" "$(repo_names)"; then
    return
  fi
  fail "No project $1 in repo.toml. The projects: $(repo_names | paste --delimiters=' ' --serial)."
}

# Fails when a project for the agents has no key system-packages. An empty list says that the
# check of the project needs no system package: a forgotten key does not look like this.
require_system_packages() {
  if [[ "$(NAME="$1" repos_config '.repos[strenv(NAME)] | has("system-packages")')" == true ]]; then
    return
  fi
  fail "$1: no key system-packages in repo.toml. Give the Ubuntu packages of its check, or []."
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
