# The release tags of a project. create-tag and create-release source this file.
# It is not executable, so mise does not show it as a task.
# shellcheck shell=bash

# Without leading zeros: rpm, dpkg and the IDE compare 08 and 8 as equal. The tasks use it.
# shellcheck disable=SC2034
readonly RELEASE_FORM='^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'

# Stops on a computer: GitHub makes each release.
require_ci() {
  if [[ "${CI:-}" == "true" ]]; then
    return
  fi
  fail "This task runs only in the CI, not on a computer."
}
