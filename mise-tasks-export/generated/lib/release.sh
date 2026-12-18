# The release tags of a project. create-tag and create-release source this file.
# It is not executable, so mise does not show it as a task.
# shellcheck shell=bash

# Without leading zeros: rpm, dpkg and the IDE compare 08 and 8 as equal.
readonly RELEASE_FORM='^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'

# The highest release tag, or nothing. The arguments are options of git tag.
highest_release_tag() {
  local tags
  tags="$(git tag --sort=version:refname "$@")" || return
  # Another tag, such as vtest, is not a release. grep fails when there is no release.
  { grep --extended-regexp "${RELEASE_FORM}" <<<"${tags}" || true; } | tail --lines=1
}

# Stops on a computer: GitHub makes each release.
require_ci() {
  if [[ "${CI:-}" == "true" ]]; then
    return
  fi
  fail "This task runs only in the CI, not on a computer."
}
