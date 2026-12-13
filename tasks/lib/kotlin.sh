# The rule set of ktlint, and its block in the .editorconfig of the project.
# A task sources it after common.sh.
# shellcheck shell=bash

readonly KOTLIN_PATH="${HARDENING_PATH}/tools/kotlin"
readonly MANAGED_FILES=".editorconfig"
readonly RULESET_PATH="${KOTLIN_PATH}/build/libs/hardening-ktlint.jar"

# Builds the ktlint rule set. Gradle does nothing when it is up to date.
build_ruleset() {
  "${KOTLIN_PATH}/gradlew" --project-dir="${KOTLIN_PATH}" --quiet jar
}

# Fails when a block of a managed file has no end mark, or no begin mark: the
# write of the block would remove the lines of the project after it.
check_block_ends() {
  local file file_path folder_path="$1"
  for file in ${MANAGED_FILES}; do
    file_path="${folder_path}/${file}"
    if [[ ! -f "${file_path}" ]]; then
      continue
    fi
    if ! awk -v begin="${BEGIN_REGEX}" -v end="${END_REGEX}" '
      $0 ~ begin { if (on) bad = 1; on = 1 }
      $0 ~ end { if (!on) bad = 1; on = 0 }
      END { exit (bad || on) }
    ' "${file_path}"; then
      fail "The marks of the managed block of ${file} are not in pairs. Each \"${BEGIN_MARK}\" needs its \"${END_MARK}\"."
    fi
  done
}

# Fails when a section of the project comes before the managed block: the
# block would then replace the exceptions of that section.
check_block_first() {
  local file_path="${PROJECT_PATH}/.editorconfig"
  if ! has_block "${file_path}"; then
    return
  fi
  if awk -v begin="${BEGIN_REGEX}" '
    $0 ~ begin { exit 0 }
    /^\[/ { exit 1 }
  ' "${file_path}"; then
    return
  fi
  fail "Move the managed block of .editorconfig above the sections of the project."
}

# Fails when the ktlint rule set does not find a known error.
check_kotlin_canary() {
  local output
  output="$(printf '%s\n' 'fun f(a: Boolean) {' '    if (a) {' '        return' \
    '    } else {' '        f(a)' '    }' '}' \
    | ktlint --ruleset="${RULESET_PATH}" --stdin 2>&1 || true)"
  if grep --quiet 'hardening:no-else' <<<"${output}"; then
    return
  fi
  fail "The ktlint rule set of Hardening does not run: ${RULESET_PATH}."
}

# Fails when a managed file is not as hardening:fix-code writes it.
check_managed_files() {
  local expected_path file status=0
  check_block_ends "${PROJECT_PATH}"
  check_block_first
  expected_path="$(mktemp -d)"
  for file in ${MANAGED_FILES}; do
    if [[ -f "${PROJECT_PATH}/${file}" ]]; then
      cp "${PROJECT_PATH}/${file}" "${expected_path}/${file}"
    fi
  done
  write_managed_files "${expected_path}"
  # A file that the update removes is a change too.
  for file in ${MANAGED_FILES}; do
    if [[ ! -f "${expected_path}/${file}" && ! -f "${PROJECT_PATH}/${file}" ]]; then
      continue
    fi
    if ! diff --new-file --unified "${PROJECT_PATH}/${file}" "${expected_path}/${file}"; then
      status=1
    fi
  done
  rm -rf "${expected_path}"
  if ((status == 0)); then
    return
  fi
  fail "A managed file changed. Run mise run hardening:fix-code."
}

# The managed block of .editorconfig, with its marks.
editorconfig_block() {
  awk -v begin="${BEGIN_REGEX}" -v end="${END_REGEX}" '
    $0 ~ begin { on = 1 }
    on { print }
    $0 ~ end { on = 0 }
  ' "${HARDENING_PATH}/.editorconfig"
}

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

# Replaces the managed block of .editorconfig, or puts it before the first
# section and its comments. The last section wins, so the exceptions of the
# project must come after it.
write_block() {
  local block="$2" file_path="$1" tmp_path
  if [[ ! -f "${file_path}" ]]; then
    printf '%s\n' "${block}" >"${file_path}"
    return
  fi
  tmp_path="$(mktemp)"
  if has_block "${file_path}"; then
    BLOCK="${block}" awk -v begin="${BEGIN_REGEX}" -v end="${END_REGEX}" '
      $0 ~ begin { print ENVIRON["BLOCK"]; skip = 1; next }
      skip && $0 ~ end { skip = 0; next }
      !skip { print }
    ' "${file_path}" >"${tmp_path}"
    replace_content "${file_path}" "${tmp_path}"
    return
  fi
  BLOCK="${block}" awk '
    !done && /^[[:space:]]*#/ { held = held $0 "\n"; next }
    !done && /^\[/ { print ENVIRON["BLOCK"]; print ""; done = 1 }
    { printf "%s", held; held = ""; print }
    END {
      printf "%s", held
      if (!done) { print ""; print ENVIRON["BLOCK"] }
    }
  ' "${file_path}" >"${tmp_path}"
  replace_content "${file_path}" "${tmp_path}"
}

# Writes the managed files of the project into the folder.
write_managed_files() {
  local target_path="$1"
  check_block_ends "${target_path}"
  # A language that the project does not include anymore loses its block.
  if ! has_language kotlin && has_block "${target_path}/.editorconfig"; then
    remove_block "${target_path}/.editorconfig"
  fi
  if has_language kotlin; then
    write_block "${target_path}/.editorconfig" "$(editorconfig_block)"
  fi
}
