# Shared code of the hardening tasks. The tasks source this file.
# It is not executable, so mise does not show it as a task.
# shellcheck shell=bash

readonly BEGIN_MARK="# >>> hardening: managed by mise run hardening:update"
readonly END_MARK="# <<< hardening"
# The real folder of Hardening: the parent of tasks/lib.
HARDENING_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
readonly HARDENING_PATH
readonly IMPORT_LINE="@tools/hardening/rules/index.md"
readonly KOTLIN_PATH="${HARDENING_PATH}/tools/kotlin"
readonly MANAGED_FILES=".editorconfig analysis_options.yaml CLAUDE.md"
readonly PROJECT_PATH="${MISE_PROJECT_ROOT:-${PWD}}"
readonly RULESET_PATH="${KOTLIN_PATH}/build/libs/hardening-ktlint.jar"
readonly SUBMODULE_PATH="tools/hardening"
readonly DART_EXCLUDE="${SUBMODULE_PATH}/**"
readonly DART_PLUGIN_PATH="${SUBMODULE_PATH}/tools/dart"

# Builds the ktlint rule set. Gradle does nothing when it is up to date.
build_ruleset() {
  "${KOTLIN_PATH}/gradlew" --project-dir="${KOTLIN_PATH}" --quiet jar
}

# Fails when a section of the project comes before the managed block: the
# block would then replace the exceptions of that section.
check_block_first() {
  local file_path="${PROJECT_PATH}/.editorconfig"
  if ! grep --fixed-strings --line-regexp --quiet -- "${BEGIN_MARK}" "${file_path}" 2>/dev/null; then
    return
  fi
  if BEGIN="${BEGIN_MARK}" awk '
    $0 == ENVIRON["BEGIN"] { exit 0 }
    /^\[/ { exit 1 }
  ' "${file_path}"; then
    return
  fi
  fail "Move the managed block of .editorconfig above the sections of the project."
}

# Fails when the Dart plugin does not find a known error: its path is wrong,
# or it does not load. dart analyze then says "No issues found!".
check_dart_canary() {
  local canary_path="${PROJECT_PATH}/hardening_canary_$$.dart"
  local output
  printf '%s\n' 'void f(bool a) {' '  if (a) {' '    return;' '  } else {' \
    '    f(a);' '  }' '}' >"${canary_path}"
  output="$(dart analyze --format=machine "${canary_path}" 2>&1 || true)"
  rm -f "${canary_path}"
  if grep --quiet 'NO_ELSE' <<<"${output}"; then
    return
  fi
  fail "The Dart plugin of Hardening does not run. Run mise run hardening:update, then restart the analysis server."
}

# Fails when a Gradle wrapper has no checksum for its distribution.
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
  fail "A Gradle wrapper has no distributionSha256Sum. Run mise run hardening:fix:"$'\n'"${missing}"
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

# Fails when a managed file is not as hardening:update writes it.
check_managed_files() {
  local expected_path file status=0
  check_block_first
  expected_path="$(mktemp -d)"
  for file in ${MANAGED_FILES}; do
    if [[ -f "${PROJECT_PATH}/${file}" ]]; then
      cp "${PROJECT_PATH}/${file}" "${expected_path}/${file}"
    fi
  done
  write_managed_files "${expected_path}"
  for file in ${MANAGED_FILES}; do
    if [[ ! -f "${expected_path}/${file}" ]]; then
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
  fail "A managed file changed. Run mise run hardening:update."
}

# Fails when the tools of mise are not locked: mise.lock in git, and
# MISE_LOCKED in the CI. A locked setting in mise.toml would also lock the
# global tools of each computer: mise reads locked_scopes only globally.
check_mise_lock() {
  if ! git -C "${PROJECT_PATH}" ls-files --error-unmatch mise.toml >/dev/null 2>&1; then
    return
  fi
  if ! git -C "${PROJECT_PATH}" ls-files --error-unmatch mise.lock >/dev/null 2>&1; then
    fail "mise.lock is not in git. Run mise lock, then add mise.lock to git."
  fi
  if [[ ! -d "${PROJECT_PATH}/.github/workflows" ]]; then
    return
  fi
  if git -C "${PROJECT_PATH}" grep --quiet 'MISE_LOCKED: "1"' -- .github/workflows; then
    return
  fi
  fail "The CI does not install with the lock. Set MISE_LOCKED: \"1\" in the env of jdx/mise-action."
}

# Fails when a rule of Hardening is off without a reason. The reason is a
# comment in the lines just above, with no blank line between them.
check_reasons() {
  local file line missing=""
  while IFS=: read -r file line _; do
    if is_generated "${PROJECT_PATH}/${file}" || has_reason "${PROJECT_PATH}/${file}" "${line}"; then
      continue
    fi
    missing="${missing}  ${file}:${line}"$'\n'
  done < <(rules_turned_off)
  if [[ -z "${missing}" ]]; then
    return
  fi
  fail "A rule of Hardening is off without a reason. Write the reason in a comment just above:"$'\n'"${missing}"
}

# Runs the checks of the repository. HARDENING_SKIP in mise.toml turns one
# off, with a reason.
check_repository() {
  if ! is_skipped gradle-checksum; then
    check_gradle_checksum
  fi
  if ! is_skipped github-actions-security; then
    check_workflows
  fi
  if ! is_skipped mise-lock; then
    check_mise_lock
  fi
}

# Runs zizmor on the workflows, with the configuration of write_zizmor_config.
check_workflows() {
  local config_path status=0
  if [[ ! -d "${PROJECT_PATH}/.github/workflows" ]]; then
    return
  fi
  config_path="$(mktemp)"
  write_zizmor_config "${config_path}"
  zizmor --config="${config_path}" --offline "${PROJECT_PATH}/.github/workflows" || status=$?
  rm -f "${config_path}"
  return "${status}"
}

# The ids of the rules of the Dart plugin: one file in rules/ for each.
dart_rules() {
  local rule_path
  for rule_path in "${HARDENING_PATH}"/tools/dart/lib/src/rules/*.dart; do
    basename "${rule_path}" .dart
  done
}

# The managed block of .editorconfig, with its marks.
editorconfig_block() {
  BEGIN="${BEGIN_MARK}" END="${END_MARK}" awk '
    $0 == ENVIRON["BEGIN"] { on = 1 }
    on { print }
    $0 == ENVIRON["END"] { on = 0 }
  ' "${HARDENING_PATH}/.editorconfig"
}

fail() {
  echo "hardening: $1" >&2
  exit 1
}

# Writes the official checksum into each Gradle wrapper that has none.
fix_gradle_checksum() {
  local file sum url
  for file in $(wrapper_properties); do
    if grep --quiet '^distributionSha256Sum=' "${PROJECT_PATH}/${file}"; then
      continue
    fi
    url="$(sed -n 's/\\//g; s/^distributionUrl=//p' "${PROJECT_PATH}/${file}")"
    sum="$(curl --fail --location --show-error --silent "${url}.sha256")"
    echo "distributionSha256Sum=${sum}" >>"${PROJECT_PATH}/${file}"
    echo "hardening: ${file}: distributionSha256Sum=${sum}"
  done
}

# Whether the language is in the languages of the project.
has_language() {
  in_list "$1" "$(languages)"
}

# Whether a comment gives a reason above the line: the lines above, up to
# a blank line, hold a comment that is not a suppression. In .editorconfig,
# the comment is often above the [section] header.
has_reason() {
  local file_path="$1" line="$2"
  awk -v target="${line}" '
    NR < target { lines[NR] = $0 }
    END {
      for (n = target - 1; n >= 1; n--) {
        if (lines[n] ~ /^[[:space:]]*$/) exit 1
        if (lines[n] ~ /^[[:space:]]*(\/\/|#)/ && lines[n] !~ /ignore(_for_file)?:|Suppress|ktlint_|zizmor:/) exit 0
      }
      exit 1
    }
  ' "${file_path}"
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
# rules of the tools find it.
is_generated() {
  head -n 10 "$1" | grep --extended-regexp --quiet '(//|#).*(GENERATED|DO NOT (EDIT|MODIFY))'
}

# Whether HARDENING_SKIP, in the [env] of mise.toml, has the rule. The
# file is read, not the environment.
is_skipped() {
  in_list "$1" "$(mise config get --file "${PROJECT_PATH}/mise.toml" env.HARDENING_SKIP 2>/dev/null || true)"
}

# The languages of the project. HARDENING_LANGUAGES in the [env] of
# mise.toml sets them. The file is read, not the environment.
languages() {
  local configured found=""
  configured="$(mise config get --file "${PROJECT_PATH}/mise.toml" env.HARDENING_LANGUAGES 2>/dev/null || true)"
  if [[ -n "${configured}" ]]; then
    echo "${configured}"
    return
  fi
  # Only the root: a pubspec.yaml in a subfolder can be a sample or a fixture.
  if [[ -n "$(git -C "${PROJECT_PATH}" ls-files -- pubspec.yaml)" ]]; then
    found="dart"
  fi
  if [[ -n "$(git -C "${PROJECT_PATH}" ls-files -- '*.kt' '*.kts')" ]]; then
    found="${found} kotlin"
  fi
  echo "${found# }"
}

# Removes the managed block and the blank lines at the end of the file.
# Removes the file when nothing stays in it.
remove_block() {
  local file_path="$1" tmp_path
  if [[ ! -f "${file_path}" ]]; then
    return
  fi
  tmp_path="$(mktemp)"
  BEGIN="${BEGIN_MARK}" END="${END_MARK}" awk '
    $0 == ENVIRON["BEGIN"] { skip = 1; next }
    skip && $0 == ENVIRON["END"] { skip = 0; next }
    skip { next }
    /^$/ { blanks = blanks "\n"; next }
    { printf "%s%s\n", blanks, $0; blanks = "" }
  ' "${file_path}" >"${tmp_path}"
  mv "${tmp_path}" "${file_path}"
  if [[ ! -s "${file_path}" ]]; then
    rm -f "${file_path}"
  fi
}

# Removes the import of the rules from the first line, and the blank line
# after it.
remove_claude_import() {
  local file_path="$1" tmp_path
  if [[ ! -f "${file_path}" ]]; then
    return
  fi
  tmp_path="$(mktemp)"
  IMPORT="${IMPORT_LINE}" awk '
    NR == 1 && $0 == ENVIRON["IMPORT"] { removed = 1; next }
    NR == 2 && removed && $0 == "" { next }
    { print }
  ' "${file_path}" >"${tmp_path}"
  mv "${tmp_path}" "${file_path}"
  if [[ ! -s "${file_path}" ]]; then
    rm -f "${file_path}"
  fi
}

# Removes the plugin and the exclude that write_dart_options adds.
remove_dart_options() {
  local file_path="$1"
  if [[ ! -f "${file_path}" ]]; then
    return
  fi
  exclude="${DART_EXCLUDE}" yq_in_place '
    del(.plugins.hardening)
    | del(.analyzer.exclude[] | select(. == strenv(exclude)))
    | del(.plugins | select(length == 0))
    | del(.analyzer.exclude | select(length == 0))
    | del(.analyzer | select(length == 0))
  ' "${file_path}"
  if [[ "$(yq 'length == 0' "${file_path}")" == "true" ]]; then
    rm -f "${file_path}"
  fi
}

# Stops in the CI: the task changes files, and only a person runs it.
require_local() {
  if [[ "${CI:-}" != "true" ]]; then
    return
  fi
  fail "This task runs only on a computer, not in the CI."
}

# Each line that turns a rule of Hardening off, as file:line:text.
rules_turned_off() {
  local dart_options
  dart_options="($(dart_rules | paste -s -d '|' -)):[[:space:]]*false"
  git -C "${PROJECT_PATH}" grep --extended-regexp --line-number \
    -e 'ignore(_for_file)?:.*hardening/' \
    -e 'Suppress\(.*ktlint:hardening' \
    -e '^ktlint_hardening' \
    -e '^HARDENING_SKIP' \
    -e 'zizmor: ignore' \
    -- . ':!*.md' || true
  git -C "${PROJECT_PATH}" grep --extended-regexp --line-number \
    -e "${dart_options}" -- ':(glob)**/analysis_options.yaml' || true
}

# Whether the Dart package at the root of the project uses Flutter.
uses_flutter() {
  grep --quiet --extended-regexp '^[[:space:]]+sdk:[[:space:]]*flutter' "${PROJECT_PATH}/pubspec.yaml" 2>/dev/null
}

# The Gradle wrapper properties of the project, one on each line.
wrapper_properties() {
  git -C "${PROJECT_PATH}" ls-files -- ':(glob)**/gradle/wrapper/gradle-wrapper.properties'
}

# Replaces the managed block, or puts it before the first section. The last
# section wins, so the exceptions of the project must come after the block.
write_block() {
  local file_path="$1" block="$2" tmp_path
  if [[ ! -f "${file_path}" ]]; then
    printf '%s\n' "${block}" >"${file_path}"
    return
  fi
  tmp_path="$(mktemp)"
  if ! grep --fixed-strings --line-regexp --quiet -- "${BEGIN_MARK}" "${file_path}"; then
    BLOCK="${block}" awk '
      !done && /^\[/ { print ENVIRON["BLOCK"]; print ""; done = 1 }
      { print }
      END { if (!done) { print ""; print ENVIRON["BLOCK"] } }
    ' "${file_path}" >"${tmp_path}"
    mv "${tmp_path}" "${file_path}"
    return
  fi
  BEGIN="${BEGIN_MARK}" BLOCK="${block}" END="${END_MARK}" awk '
    $0 == ENVIRON["BEGIN"] { print ENVIRON["BLOCK"]; skip = 1; next }
    skip && $0 == ENVIRON["END"] { skip = 0; next }
    !skip { print }
  ' "${file_path}" >"${tmp_path}"
  mv "${tmp_path}" "${file_path}"
}

# Puts the import of the rules on the first line of CLAUDE.md.
write_claude_import() {
  local file_path="$1" tmp_path
  if [[ ! -f "${file_path}" ]]; then
    printf '%s\n' "${IMPORT_LINE}" >"${file_path}"
    return
  fi
  if [[ "$(head -n 1 "${file_path}")" == "${IMPORT_LINE}" ]]; then
    return
  fi
  tmp_path="$(mktemp)"
  {
    printf '%s\n\n' "${IMPORT_LINE}"
    cat "${file_path}"
  } >"${tmp_path}"
  mv "${tmp_path}" "${file_path}"
}

# Sets the plugin of Hardening in analysis_options.yaml. YAML keys are
# unique, so yq changes the keys: a block between marks cannot merge.
# A rule that is false stays false: it is an exception of the project.
write_dart_options() {
  local file_path="$1" rule rules
  rules="$(dart_rules)"
  touch "${file_path}"
  yq_in_place "
    .plugins.hardening.path = \"${DART_PLUGIN_PATH}\"
    | .plugins.hardening.diagnostics |= (. // {})
    | .analyzer.exclude = ((.analyzer.exclude // []) + [\"${DART_EXCLUDE}\"] | unique | sort)
  " "${file_path}"
  for rule in ${rules}; do
    yq_in_place "with(.plugins.hardening.diagnostics; select(has(\"${rule}\") | not) | .${rule} = true)" "${file_path}"
  done
  for rule in $(yq '.plugins.hardening.diagnostics | keys | .[]' "${file_path}"); do
    if in_list "${rule}" "${rules}"; then
      continue
    fi
    yq_in_place "del(.plugins.hardening.diagnostics.${rule})" "${file_path}"
  done
  yq_in_place '.plugins.hardening.diagnostics |= sort_keys(.)' "${file_path}"
}

# Writes the managed files of the project into the folder.
write_managed_files() {
  local target_path="$1"
  write_claude_import "${target_path}/CLAUDE.md"
  if has_language dart; then
    write_dart_options "${target_path}/analysis_options.yaml"
  fi
  if has_language kotlin; then
    write_block "${target_path}/.editorconfig" "$(editorconfig_block)"
  fi
}

# Writes the zizmor configuration: the one of the project keeps its
# exceptions, and the one of Hardening wins on the same keys.
write_zizmor_config() {
  local hardening_config_path="${HARDENING_PATH}/tools/repo/zizmor.yml" project_config_path
  cp "${hardening_config_path}" "$1"
  for project_config_path in "${PROJECT_PATH}/.github/zizmor.yml" "${PROJECT_PATH}/zizmor.yml"; do
    if [[ ! -f "${project_config_path}" ]]; then
      continue
    fi
    # shellcheck disable=SC2016 # $item is a variable of yq, not of the shell.
    yq eval-all '. as $item ireduce ({}; . * $item)' "${project_config_path}" "${hardening_config_path}" >"$1"
  done
}

# Edits a YAML file with yq. yq removes the blank lines but keeps the
# comments, so a mark comment stands in for each blank line.
yq_in_place() {
  local expression="$1" file_path="$2" tmp_path
  tmp_path="$(mktemp)"
  sed 's/^[[:space:]]*$/#hardening-blank/' "${file_path}" >"${tmp_path}"
  yq --inplace "${expression}" "${tmp_path}"
  sed 's/^[[:space:]]*#hardening-blank$//' "${tmp_path}" >"${file_path}"
  rm -f "${tmp_path}"
}
