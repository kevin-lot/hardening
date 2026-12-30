# The checksum of the Gradle wrapper (rule gradle-checksum).
# A task sources it after common.sh.
# shellcheck shell=bash

# Fails when a Gradle wrapper has no checksum for its distribution.
# hardening-rule: gradle-checksum
check_gradle_checksum() {
  local file missing=""
  for file in $(wrapper_properties); do
    if grep --quiet '^distributionSha256Sum=' "${PROJECT_PATH}/${file}"; then
      continue
    fi
    missing="${missing}  ${file}"$'\n'
  done
  if [[ -z "${missing}" ]]; then
    return
  fi
  fail "A Gradle wrapper has no distributionSha256Sum. Run mise run local:apply-rules-to-target in Hardening:"$'\n'"${missing}"
}

# Writes the official checksum into each Gradle wrapper that has none.
fix_gradle_checksum() {
  local file sum url
  for file in $(wrapper_properties); do
    if grep --quiet '^distributionSha256Sum=' "${PROJECT_PATH}/${file}"; then
      continue
    fi
    url="$(sed --quiet 's/\\//g; s/^distributionUrl=//p' "${PROJECT_PATH}/${file}")"
    sum="$(curl --fail --location --show-error --silent "${url}.sha256")"
    echo "distributionSha256Sum=${sum}" >>"${PROJECT_PATH}/${file}"
    echo "hardening: ${file}: distributionSha256Sum=${sum}"
  done
}

# The Gradle wrapper properties of the project, one on each line.
wrapper_properties() {
  git -C "${PROJECT_PATH}" ls-files -- ':(glob)**/gradle/wrapper/gradle-wrapper.properties'
}
