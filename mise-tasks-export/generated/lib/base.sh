# The code that each task of mise-tasks-export sources first. The sync puts it in each copy of these
# tasks, so it holds only what they use. common.sh sources it for the other tasks of Hardening.
# shellcheck shell=bash

# The folder of the project. The tasks that source this file use it.
# shellcheck disable=SC2034
readonly PROJECT_PATH="${MISE_PROJECT_ROOT:-${PWD}}"

fail() {
  echo "hardening: $1" >&2
  exit 1
}

# Stops on a computer: GitHub makes each release.
require_ci() {
  if [[ "${CI:-}" == "true" ]]; then
    return
  fi
  fail "This task runs only in the CI, not on a computer."
}
