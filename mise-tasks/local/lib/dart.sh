# The plugin of Dart in analysis_options.yaml, only while a task runs, and the format of the code.
# A task sources it after common.sh.
# shellcheck shell=bash

# The known error of check_dart_canary: the analyzer needs it in the project.
readonly DART_CANARY_PATH="${PROJECT_PATH}/hardening_canary_$$.dart"
readonly DART_OPTIONS_PATH="${PROJECT_PATH}/analysis_options.yaml"

# The rules of the Dart plugin that are active in the project, on one line.
active_dart_rules() {
  local active guideline rule
  local -a rules=()
  active="$(active_rules)"
  for rule in $(dart_rules); do
    # The callers run this function in $(...), where set -e is off.
    guideline="$(rule_of_file "${HARDENING_PATH}/tools/dart/lib/src/rules/${rule}.dart")" || return
    if in_list "${guideline}" "${active}"; then
      rules+=("${rule}")
    fi
  done
  echo "${rules[*]}"
}

# Adds the Dart plugin with the rules given to analysis_options.yaml, only while a task runs:
# remove_dart_block removes it. Without a plugins key, the block has this key.
add_dart_block() {
  local tmp_path
  tmp_path="$(mktemp)"
  touch "${DART_OPTIONS_PATH}"
  BLOCK="$(dart_block "$1")" awk -v begin="${BEGIN_MARK}" -v end="${END_MARK}" '
    { print }
    !done && /^plugins:[[:space:]]*(#.*)?$/ { print_block("  "); done = 1 }
    END { if (!done) print_block("") }
    function print_block(indent) {
      print indent "# " begin
      if (indent == "") print "plugins:"
      print ENVIRON["BLOCK"]
      print indent "# " end
    }
  ' "${DART_OPTIONS_PATH}" >"${tmp_path}"
  replace_content "${DART_OPTIONS_PATH}" "${tmp_path}"
}

# Runs the analyzer on the project: the lints of the project, and the rules of the block.
analyze_dart() {
  if uses_flutter; then
    flutter analyze
    return
  fi
  dart analyze --fatal-infos
}

# Corrects the files given with the active rules. dart fix does not apply the fixes of a plugin: a program does it.
apply_dart_rules() {
  local rules
  dart pub get --directory="${HARDENING_PATH}/tools/dart" >/dev/null
  rules="$(active_dart_rules)"
  dart "${HARDENING_PATH}/tools/dart/bin/apply_dart_rules.dart" "--rules=${rules// /,}" "$@"
}

# Fails when analysis_options.yaml has a block of Hardening: a task that
# stopped left it, or an old version wrote it. It must not go into a commit.
check_dart_block_removed() {
  if ! has_block "${DART_OPTIONS_PATH}"; then
    return
  fi
  fail "analysis_options.yaml has a block of Hardening. Remove the lines from \"${BEGIN_MARK}\" to \"${END_MARK}\": a task writes them only while it runs."
}

# Fails when the Dart plugin does not find a known error.
check_dart_canary() {
  local output
  printf '%s\n' 'void f(bool a) {' '  if (a) {' '    return;' '  } else {' \
    '    f(a);' '  }' '}' >"${DART_CANARY_PATH}"
  output="$(dart analyze --format=machine "${DART_CANARY_PATH}" 2>&1 || true)"
  rm -f "${DART_CANARY_PATH}"
  if grep --quiet 'NO_ELSE' <<<"${output}"; then
    return
  fi
  fail "The Dart plugin of Hardening does not run: ${HARDENING_PATH}/tools/dart."
}

# Fails when dart format does not keep the last comma of a list: the comma gives one argument on each line.
# hardening-rule: one-argument-per-line
check_dart_commas() {
  if is_skipped one-argument-per-line; then
    return
  fi
  check_dart_formatter one-argument-per-line trailing_commas preserve
}

# Fails when a Dart file is not as format_dart writes it.
check_dart_format() {
  local -a files=()
  mapfile -d '' -t files < <(git ls-files -z -- '*.dart' | written_dart_files)
  if ((${#files[@]} == 0)); then
    return
  fi
  if ! format_dart --output=none --set-exit-if-changed "${files[@]}"; then
    fail "These Dart files are not in the format of dart format."
  fi
}

# Fails when analysis_options.yaml does not give the value of a setting of the formatter. The arguments are the
# rule, the setting and its value. dart format reads the nearest file above the code.
check_dart_formatter() {
  local found folder_path rule="$1" setting="$2" value="$3"
  while IFS= read -r folder_path; do
    found="$(yq ".formatter.${setting} | ... comments = \"\"" \
      "$(nearest_file "${folder_path}" analysis_options.yaml)" 2>/dev/null || true)"
    if [[ "${found}" != "${value}" ]]; then
      fail "analysis_options.yaml: set ${setting}: ${value} in formatter (rule ${rule})."
    fi
  done < <(package_folders pubspec.yaml)
}

# Checks the active rules with the plugin. The plugin is at a path of this computer: its block is in
# analysis_options.yaml only while the analyzer runs. The canary needs all the rules: the project can have no-else off.
check_dart_rules() {
  local rules
  add_dart_block "$(dart_rules)"
  check_dart_canary
  remove_dart_block
  rules="$(active_dart_rules)"
  if [[ -n "${rules}" ]]; then
    add_dart_block "${rules}"
  fi
  analyze_dart
}

# Fails when analysis_options.yaml does not give the width of a line.
# hardening-rule: line-width
check_dart_width() {
  if is_skipped line-width; then
    return
  fi
  check_dart_formatter line-width page_width "${LINE_WIDTH}"
}

# The Dart plugin in the clone, with the rules given.
dart_block() {
  local rule
  printf '%s\n' "  hardening:" "    path: ${HARDENING_PATH}/tools/dart" "    diagnostics:"
  for rule in $1; do
    printf '      %s: true\n' "${rule}"
  done
}

# The ids of the rules of the Dart plugin: one file in rules/ for each.
dart_rules() {
  local rule_path
  for rule_path in "${HARDENING_PATH}"/tools/dart/lib/src/rules/*.dart; do
    basename "${rule_path}" .dart
  done
}

# Runs dart format, with the packages of the project: it reads there the version of Dart of the
# project, which gives the style. Without them, it takes the style of the SDK.
format_dart() {
  local folder_path
  local -a folder_paths=()
  mapfile -t folder_paths < <(package_folders pubspec.yaml)
  for folder_path in "${folder_paths[@]}"; do
    if [[ ! -f "${folder_path}/.dart_tool/package_config.json" ]]; then
      get_dart_packages "${folder_path}" || return
    fi
  done
  dart format "$@"
}

# Gets the packages of a folder, with the versions of its lock file when it has one. A new Flutter SDK
# has its packages only after flutter runs: flutter gets them when one package of the folder uses it,
# for example in a workspace.
get_dart_packages() {
  local folder_path="$1" tool=dart
  local -a options=()
  if git -C "${folder_path}" grep --extended-regexp --quiet '^[[:space:]]+sdk:[[:space:]]*flutter' -- '*pubspec.yaml'; then
    tool=flutter
  fi
  if [[ -f "${folder_path}/pubspec.lock" ]]; then
    options+=(--enforce-lockfile)
  fi
  (cd "${folder_path}" && "${tool}" pub get "${options[@]}" >/dev/null)
}

# Removes the block that add_dart_block added, and the file when it has no
# other line.
remove_dart_block() {
  local tmp_path
  if ! has_block "${DART_OPTIONS_PATH}"; then
    return
  fi
  tmp_path="$(mktemp)"
  awk -v begin="${BEGIN_REGEX}" -v end="${END_REGEX}" '
    $0 ~ begin { skip = 1 }
    !skip { print }
    $0 ~ end { skip = 0 }
  ' "${DART_OPTIONS_PATH}" >"${tmp_path}"
  replace_content "${DART_OPTIONS_PATH}" "${tmp_path}"
  if [[ ! -s "${DART_OPTIONS_PATH}" ]]; then
    rm -f "${DART_OPTIONS_PATH}"
  fi
}

# Whether the Dart package at the root of the project uses Flutter.
uses_flutter() {
  grep --extended-regexp --quiet '^[[:space:]]+sdk:[[:space:]]*flutter' "${PROJECT_PATH}/pubspec.yaml" 2>/dev/null
}

# The files of the input that a person wrote: not the generated ones, and not those that git has but
# the disk does not. The names end with a NUL.
written_dart_files() {
  local file
  while IFS= read -d '' -r file; do
    if [[ -f "${file}" ]] && ! is_generated "${file}"; then
      printf '%s\0' "${file}"
    fi
  done
}
