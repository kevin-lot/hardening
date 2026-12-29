# The projects where the agents work: the tables agents.<name> of repo.toml and repo.local.toml, and
# their copy in JSON in the variable AGENT_PROJECTS of GitHub (decision 0006). A task sources it after
# common.sh and repos.sh.
# shellcheck shell=bash

# The keys of a project of the agents.
readonly AGENT_KEYS="enabled languages system-packages url"

# Runs a yq expression on the JSON of AGENT_PROJECTS. load_agent_projects comes first.
agent_projects() {
  yq --input-format=json --output-format=yaml "$1" <<<"${AGENT_PROJECTS}"
}

# Fails when the projects of the agents are not complete: all the errors come before the first run,
# because each run costs money.
check_agent_projects() {
  local errors="" hardening key kind name names unknown
  kind="$(agent_projects 'tag' 2>/dev/null)" || fail "AGENT_PROJECTS is not JSON."
  if [[ "${kind}" != '!!map' ]]; then
    fail "AGENT_PROJECTS has no project."
  fi
  names="$(agent_projects 'keys | .[]')"
  if [[ -z "${names}" ]]; then
    fail "AGENT_PROJECTS has no project."
  fi
  hardening="$(hardening_name)" || return
  while IFS= read -r name; do
    # An agent works in a checkout next to Hardening: it cannot be Hardening itself.
    if [[ "${name}" == "${hardening}" ]]; then
      errors="${errors}  ${name}: the agents do not work on Hardening"$'\n'
      continue
    fi
    kind="$(NAME="${name}" agent_projects '.[strenv(NAME)] | tag')"
    if [[ "${kind}" != '!!map' ]]; then
      errors="${errors}  ${name}: not a table of keys"$'\n'
      continue
    fi
    while read -r key kind; do
      if [[ "$(NAME="${name}" KEY="${key}" agent_projects '.[strenv(NAME)][strenv(KEY)] | tag')" != "${kind}" ]]; then
        errors="${errors}  ${name}: the key ${key} is missing or has the wrong type"$'\n'
      fi
    done <<<$'enabled !!bool\nsystem-packages !!seq\nurl !!str'
    # Without a url, gh looks for the pull request in Hardening.
    if [[ "$(NAME="${name}" agent_projects '.[strenv(NAME)].url')" == "" ]]; then
      errors="${errors}  ${name}: the key url is empty"$'\n'
    fi
    kind="$(NAME="${name}" agent_projects '.[strenv(NAME)].languages | tag')"
    if [[ "${kind}" != '!!null' && "${kind}" != '!!seq' ]]; then
      errors="${errors}  ${name}: the key languages is not a list"$'\n'
    fi
    unknown="$(NAME="${name}" agent_projects '.[strenv(NAME)] | keys | .[]')"
    for key in ${unknown}; do
      if ! in_list "${key}" "${AGENT_KEYS}"; then
        errors="${errors}  ${name}: unknown key ${key}. The keys: ${AGENT_KEYS}"$'\n'
      fi
    done
  done <<<"${names}"
  if [[ -n "${errors}" ]]; then
    fail "The projects of the agents have errors:"$'\n'"${errors}"
  fi
}

# Puts the projects of the agents in AGENT_PROJECTS. A workflow gives the variable. On a computer, gh
# reads it on GitHub: the agents start there.
load_agent_projects() {
  if [[ -z "${AGENT_PROJECTS+set}" ]]; then
    AGENT_PROJECTS="$(cd "${HARDENING_PATH}" && gh variable get AGENT_PROJECTS)" \
      || fail "gh cannot read the variable AGENT_PROJECTS. Run mise run local:send-agent-projects-to-github."
  fi
  if [[ -z "${AGENT_PROJECTS}" ]]; then
    fail "The variable AGENT_PROJECTS is empty. On a computer, run mise run local:send-agent-projects-to-github."
  fi
  check_agent_projects
}

# The number of the open pull request of a branch in a project. Empty without one. A fork can have a
# branch with the same name: its pull request does not count.
open_pull_request() {
  local url
  url="$(NAME="$1" agent_projects '.[strenv(NAME)].url')"
  gh pr list --head "$2" --jq '[.[] | select(.isCrossRepository | not)][0].number // empty' \
    --json isCrossRepository,number --repo "${url}" --state open
}

# Fails when AGENT_PROJECTS does not have the project.
require_agent_project() {
  local names
  names="$(agent_projects 'keys | .[]')"
  if in_list "$1" "${names}"; then
    return
  fi
  fail "The agents have no project \"$1\". Their projects: $(paste --delimiters=' ' --serial <<<"${names}")."
}
