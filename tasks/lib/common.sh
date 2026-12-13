# Shared code of the hardening tasks. The tasks source this file.
# It is not executable, so mise does not show it as a task.
# shellcheck shell=bash

readonly BEGIN_MARK=">>> hardening"
readonly END_MARK="<<< hardening"
# The real folder of Hardening: the parent of tasks/lib.
HARDENING_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
readonly HARDENING_PATH
readonly KOTLIN_PATH="${HARDENING_PATH}/tools/kotlin"
readonly HARDENING_URL="https://github.com/kevin-lot/hardening.git"
readonly MANAGED_FILES=".editorconfig"
readonly PROJECT_PATH="${MISE_PROJECT_ROOT:-${PWD}}"
readonly RULESET_PATH="${KOTLIN_PATH}/build/libs/hardening-ktlint.jar"
readonly RUST_PATH="${HARDENING_PATH}/tools/rust"
# The known error of check_dart_canary: the analyzer needs it in the project.
readonly DART_CANARY_PATH="${PROJECT_PATH}/hardening_canary_$$.dart"
readonly DART_OPTIONS_PATH="${PROJECT_PATH}/analysis_options.yaml"
# A mark line: a comment of the format around the mark, with any indent.
readonly BEGIN_REGEX="^[[:space:]]*(#|<!--) ${BEGIN_MARK}( -->)?[[:space:]]*\$"
readonly END_REGEX="^[[:space:]]*(#|<!--) ${END_MARK}( -->)?[[:space:]]*\$"

# Adds the Dart plugin to analysis_options.yaml, only while a task runs:
# remove_dart_block removes it. Without a plugins key, the block has this key.
add_dart_block() {
  local tmp_path
  tmp_path="$(mktemp)"
  touch "${DART_OPTIONS_PATH}"
  BLOCK="$(dart_block)" awk -v begin="${BEGIN_MARK}" -v end="${END_MARK}" '
    { print }
    !done && /^plugins:[[:space:]]*(#.*)?$/ { write_block("  "); done = 1 }
    END { if (!done) write_block("") }
    function write_block(indent) {
      print indent "# " begin
      if (indent == "") print "plugins:"
      print ENVIRON["BLOCK"]
      print indent "# " end
    }
  ' "${DART_OPTIONS_PATH}" >"${tmp_path}"
  replace_content "${DART_OPTIONS_PATH}" "${tmp_path}"
}

# Builds the ktlint rule set. Gradle does nothing when it is up to date.
build_ruleset() {
  "${KOTLIN_PATH}/gradlew" --project-dir="${KOTLIN_PATH}" --quiet jar
}

# Runs actionlint on the workflows that a person writes (rule github-actions-ci).
check_actionlint() {
  local file
  local -a files=()
  while IFS= read -r -d '' file; do
    if ! is_generated "${PROJECT_PATH}/${file}"; then
      files+=("${file}")
    fi
  done < <(workflow_files)
  if ((${#files[@]} == 0)); then
    return
  fi
  # actionlint 1.7.12 does not know concurrency.queue of GitHub (rhysd/actionlint, issue 657).
  if ! (cd "${PROJECT_PATH}" && actionlint -ignore 'unexpected key "queue" for "concurrency" section' "${files[@]}"); then
    fail "actionlint reports a problem in a workflow (rule github-actions-ci)."
  fi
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

# The gate job of ci.yml, and a timeout for each job (rule github-actions-ci).
check_ci() {
  local found
  found="$(ci_findings)"
  if [[ -z "${found}" ]]; then
    return
  fi
  fail "A workflow does not follow the rule github-actions-ci:"$'\n'"${found}"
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
  fail "A Gradle wrapper has no distributionSha256Sum. Run mise run hardening:fix-code:"$'\n'"${missing}"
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

# Fails when the tools of mise are not locked: mise.lock in git, and
# MISE_LOCKED in the CI. A locked setting in mise.toml would also lock the
# global tools of each computer: mise reads locked_scopes only globally.
check_mise_lock() {
  local found
  if ! git -C "${PROJECT_PATH}" ls-files --error-unmatch mise.toml >/dev/null 2>&1; then
    return
  fi
  if ! git -C "${PROJECT_PATH}" ls-files --error-unmatch mise.lock >/dev/null 2>&1; then
    fail "mise.lock is not in git. Run mise lock, then add mise.lock to git."
  fi
  found="$(mise_lock_findings)"
  if [[ -z "${found}" ]]; then
    return
  fi
  fail "The CI does not install with the lock. Set MISE_LOCKED: \"1\" in the env of the workflow, of the job or of the step:"$'\n'"${found}"
}

# Fails when a task of the project is not in the group local (rule project-tasks).
check_project_tasks() {
  local found
  found="$(project_task_findings)" || return
  if [[ -z "${found}" ]]; then
    return
  fi
  fail "A task of the project is not in mise-tasks/local/ (rule project-tasks):"$'\n'"${found}"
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
  if ! is_skipped github-actions-ci; then
    check_actionlint
    check_ci
  fi
  if ! is_skipped github-actions-order; then
    check_workflow_order
  fi
  if ! is_skipped github-actions-security; then
    check_workflows
  fi
  if ! is_skipped gradle-checksum; then
    check_gradle_checksum
  fi
  if ! is_skipped mise-lock; then
    check_mise_lock
  fi
  if ! is_skipped project-tasks; then
    check_project_tasks
  fi
  if ! is_skipped shell; then
    check_shell
  fi
}

# Fails when clippy permits a panic outside the tests (rule no-unwrap), asks
# for let … else (rule no-else) or for if let (rule no-if-let). The lints of
# Cargo.toml do the check.
check_rust_lints() {
  local key level lint
  if ! is_skipped no-unwrap; then
    for lint in expect_used unwrap_used; do
      if ! in_list "$(clippy_level "${lint}")" "deny forbid"; then
        fail "Cargo.toml: set ${lint} = \"deny\" in [workspace.lints.clippy] or [lints.clippy] (rule no-unwrap)."
      fi
    done
    for key in allow-expect-in-tests allow-unwrap-in-tests; do
      if [[ "$(yq --input-format=toml --output-format=yaml ".\"${key}\" | ... comments = \"\"" "${PROJECT_PATH}/clippy.toml" 2>/dev/null)" != true ]]; then
        fail "clippy.toml: set ${key} = true. A test fails with a panic (rule no-unwrap)."
      fi
    done
  fi
  # pedantic turns on manual_let_else, which asks for let … else.
  level="$(clippy_level manual_let_else)"
  if [[ -z "${level}" ]]; then
    level="$(clippy_level pedantic)"
  fi
  if in_list "${level}" "deny forbid warn"; then
    fail "Cargo.toml: set manual_let_else = \"allow\". It asks for let … else (rule no-else)."
  fi
  # single_match is on by default, and asks for if let.
  if [[ "$(clippy_level single_match)" != allow ]]; then
    fail "Cargo.toml: set single_match = \"allow\". It asks for if let (rule no-if-let)."
  fi
}

# Checks the order of the Rust files of git with order-check, the let … else
# of rule no-else and the if let of rule no-if-let. It skips the generated
# files, and the files of git that are not on the disk.
check_rust_order() {
  local file
  local -a files=()
  while IFS= read -r -d '' file; do
    if [[ -f "${file}" ]] && ! is_generated "${file}"; then
      files+=("${file}")
    fi
  done < <(git ls-files -z -- '*.rs')
  if ((${#files[@]} == 0)); then
    return
  fi
  cargo run --locked --manifest-path="${RUST_PATH}/Cargo.toml" --quiet -- "${files[@]}"
}

# Fails when a key of a workflow is out of order: keys sorted without case,
# jobs last, each job after its needs, then by name (rule github-actions-order).
# Runs shellcheck and shfmt, and checks the place of main in the shell scripts (rule shell).
check_shell() {
  local file found
  local -a files=()
  while IFS= read -r -d '' file; do
    files+=("${file}")
  done < <(shell_scripts)
  if ((${#files[@]} == 0)); then
    return
  fi
  if ! (cd "${PROJECT_PATH}" && shellcheck --external-sources "${files[@]}"); then
    fail "shellcheck reports a problem in a shell script (rule shell)."
  fi
  if ! (cd "${PROJECT_PATH}" && run_shfmt --diff "${files[@]}"); then
    fail "A shell script is not in the format of shfmt. Run mise run hardening:fix-code (rule shell)."
  fi
  found="$(cd "${PROJECT_PATH}" && shell_layout_findings "${files[@]}")"
  if [[ -z "${found}" ]]; then
    return
  fi
  fail "main is not at the end of a shell script (rule shell):"$'\n'"${found}"
}

check_workflow_order() {
  local file found
  found="$(
    while IFS= read -r -d '' file; do
      if is_generated "${PROJECT_PATH}/${file}"; then
        continue
      fi
      workflow_order_findings "${file}"
    done < <(workflow_files)
  )"
  if [[ -z "${found}" ]]; then
    return
  fi
  fail "A key of a workflow is out of order:"$'\n'"${found}"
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

# The jobs with a runner and without timeout-minutes, in all the workflows.
# A job that calls a workflow has no runner. The faults of the gate job and of
# the concurrency, in ci.yml (rule github-actions-ci).
ci_findings() {
  local file
  while IFS= read -r -d '' file; do
    if is_generated "${PROJECT_PATH}/${file}"; then
      continue
    fi
    # The $ names are variables of yq and of awk, and the backticks are text, not commands.
    # shellcheck disable=SC2016
    {
      yq '["concurrency", (.concurrency["cancel-in-progress"] // "" | tostring)] | @tsv' "${PROJECT_PATH}/${file}"
      yq '.jobs // {} | to_entries | .[] | ["job", .key, (.key | line), (.value.if // ""),
        ((.value.needs // []) | [] + . | join(" ")), (.value | has("runs-on")), (.value | has("timeout-minutes"))] | @tsv' \
        "${PROJECT_PATH}/${file}"
    } | awk -F '\t' -v file="${file}" '
      function report(line, message) { printf "  %s:%s: %s\n", file, line, message }
      function check_gate(  i, list) {
        if (!("check-all-jobs" in needs)) {
          report(1, "no job `check-all-jobs`: add the gate job")
          return
        }
        if (condition["check-all-jobs"] != "always()") report(at["check-all-jobs"], "job `check-all-jobs` runs with `if: always()`")
        split(needs["check-all-jobs"], list, " ")
        for (i in list) needed[list[i]] = 1
        for (i = 1; i <= count; i++) {
          if (names[i] != "check-all-jobs" && !(names[i] in needed)) report(at[names[i]], "job `" names[i] "` is not in the needs of `check-all-jobs`")
        }
      }
      $1 == "concurrency" { cancel = $2 }
      $1 == "job" {
        names[++count] = $2
        at[$2] = $3
        condition[$2] = $4
        needs[$2] = $5
        if ($6 == "true" && $7 == "false") report($3, "job `" $2 "` has no `timeout-minutes`")
      }
      END {
        if (file != ".github/workflows/ci.yml") exit
        check_gate()
        if (cancel !~ /github\.event_name == .pull_request./) report(1, "set the concurrency of the rule: a new push to a pull request cancels its old run")
      }
    '
  done < <(workflow_files)
}

# The level of a clippy lint in the Cargo.toml of the project: its value,
# or the level of its table, without its comments. Empty when the lint is
# not set.
clippy_level() {
  yq --input-format=toml --output-format=yaml \
    "(.workspace.lints.clippy.$1 // .lints.clippy.$1 // \"\") | (.level // .) | ... comments = \"\"" \
    "${PROJECT_PATH}/Cargo.toml" 2>/dev/null || true
}

# The Dart plugin in the clone, with all its rules on.
dart_block() {
  local rule
  printf '%s\n' "  hardening:" "    path: ${HARDENING_PATH}/tools/dart" "    diagnostics:"
  for rule in $(dart_rules); do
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

# The managed block of .editorconfig, with its marks.
editorconfig_block() {
  awk -v begin="${BEGIN_REGEX}" -v end="${END_REGEX}" '
    $0 ~ begin { on = 1 }
    on { print }
    $0 ~ end { on = 0 }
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

# Whether the project has a gh aw workflow: a lock file in git, with its
# source in git. gh aw opens its pull requests with the token of the workflow.
has_agentic_workflow() {
  local file
  while IFS= read -r -d '' file; do
    if [[ "$(workflow_source "${file}")" == *.md ]]; then
      return 0
    fi
  done < <(git -C "${PROJECT_PATH}" ls-files -z -- '.github/workflows/*.lock.yml')
  return 1
}

# Whether the file has a managed block.
has_block() {
  grep --extended-regexp --quiet -- "${BEGIN_REGEX}" "$1" 2>/dev/null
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
        if (lines[n] ~ /^[[:space:]]*(\/\/|#)/ && lines[n] !~ /ignore(_for_file)?:|Suppress|ktlint_|zizmor:|order-check:|[<>]{3} hardening/) exit 0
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
# A shell script: the extension .sh or .bash, or a shebang of bash or sh.
is_shell_script() {
  if [[ ! -f "$1" ]]; then
    return 1
  fi
  case "$1" in
  *.bash | *.sh) return 0 ;;
  esac
  head -n 1 "$1" | grep --extended-regexp --quiet '^#!.*[/ ](ba)?sh([[:space:]]|$)'
}

is_skipped() {
  in_list "$1" "$(mise config get --file "${PROJECT_PATH}/mise.toml" env.HARDENING_SKIP 2>/dev/null || true)"
}

# The languages of the project: the task folders of Hardening that it
# includes, for example tasks-dart. An include is a git:: URL, with a ref to
# test a branch, or the path of a local Hardening in mise.local.toml.
languages() {
  local include
  while IFS= read -r include; do
    include="${include%\"}"
    include="${include#\"}"
    if [[ "${include}" =~ ^git::"${HARDENING_URL}"//tasks-([a-z]+)(\?ref=.+)?$ ]]; then
      echo "${BASH_REMATCH[1]}"
      continue
    fi
    if [[ "$(realpath --canonicalize-missing "${include}")" =~ ^"${HARDENING_PATH}"/tasks-([a-z]+)$ ]]; then
      echo "${BASH_REMATCH[1]}"
    fi
  done < <(cd "${PROJECT_PATH}" && mise config get task_config.includes 2>/dev/null | grep --extended-regexp --only-matching '"[^"]*"') \
    | sort --unique | paste --serial --delimiters=' '
}

# The steps of jdx/mise-action without MISE_LOCKED "1" in their env, the env
# of their job or the env of the workflow (rule mise-lock). A finding in a gh
# aw lock file names its source first: the lock file is generated.
mise_lock_findings() {
  local file prefix source suffix
  while IFS= read -r -d '' file; do
    source="$(workflow_source "${file}")"
    if [[ -z "${source}" ]]; then
      continue
    fi
    prefix=""
    suffix=""
    if [[ "${source}" != "${file}" ]]; then
      prefix="${source} ("
      suffix=")"
    fi
    # The $ names are variables of yq, and the backticks are text, not commands.
    # shellcheck disable=SC2016
    FILE="${file}" PREFIX="${prefix}" SUFFIX="${suffix}" yq '
      (.env.MISE_LOCKED // "") as $workflow | .jobs // {} | to_entries | .[] | .key as $job
      | (.value.env.MISE_LOCKED // $workflow) as $locked | .value.steps // [] | .[]
      | select((.uses // "") | test("^jdx/mise-action@"))
      | select(((.env.MISE_LOCKED // $locked) | tostring) != "1")
      | "  " + strenv(PREFIX) + strenv(FILE) + ":" + (line | tostring) + strenv(SUFFIX) + ": job `" + $job + "`: jdx/mise-action does not install with the lock"
    ' "${PROJECT_PATH}/${file}" | grep --invert-match '^$' || true
  done < <(workflow_files)
}

# The tasks in git that the project gives without the group local, one on each line.
# mise gives the list: a sourced file that is not executable is not a task.
project_task_findings() {
  local found name source tasks
  tasks="$(mise --cd "${PROJECT_PATH}" tasks ls --hidden --json --no-global)" || fail "mise does not list the tasks of the project."
  found="$(yq --input-format=json --output-format=tsv \
    '[.[] | select(.name | test("^local:") | not) | [.source, .name]]' <<<"${tasks}")" || fail "yq does not read the tasks of the project."
  while IFS=$'\t' read -r source name; do
    if [[ -n "${source}" ]] && git -C "${PROJECT_PATH}" ls-files --error-unmatch -- "${source}" >/dev/null 2>&1; then
      echo "  ${source#"${PROJECT_PATH}/"}: ${name}"
    fi
  done <<<"${found}"
}

# Moves a clone to the last commit of its branch. Fails when the clone
# does not move: it is up to date, or the remote is not available.
pull_clone() {
  local clone_path="$1"
  if ! git -C "${clone_path}" fetch --quiet origin; then
    echo "hardening: ${clone_path}: the remote is not available. The tasks use the commit $(git -C "${clone_path}" rev-parse --short HEAD)." >&2
    return 1
  fi
  if [[ "$(git -C "${clone_path}" rev-parse HEAD)" == "$(git -C "${clone_path}" rev-parse '@{upstream}')" ]]; then
    return 1
  fi
  git -C "${clone_path}" merge --ff-only --quiet '@{upstream}'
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

# Removes the block that add_dart_block added, and the file when it has no
# other line.
remove_dart_block() {
  local tmp_path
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

# Gives a file the content of a temporary file, and removes this one. The file
# keeps its mode: mktemp makes a file that only its owner can read.
replace_content() {
  local file_path="$1" tmp_path="$2"
  cat "${tmp_path}" >"${file_path}"
  rm -f "${tmp_path}"
}

# Stops on a computer: GitHub makes each release.
require_ci() {
  if [[ "${CI:-}" == "true" ]]; then
    return
  fi
  fail "This task runs only in the CI, not on a computer."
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
  git -C "${PROJECT_PATH}" grep --extended-regexp --line-number \
    -e 'ignore(_for_file)?:.*hardening/' \
    -e 'Suppress\(.*ktlint:hardening' \
    -e '^ktlint_hardening' \
    -e '^HARDENING_(AUDIT|SHELL)_EXCLUDE' \
    -e '// order-check: keep' \
    -e '^HARDENING_SKIP' \
    -e 'zizmor: ignore' \
    -- . ':!*.md' || true
}

# Whether the Dart package at the root of the project uses Flutter.
# shfmt with the format of the shell scripts (rule shell). With options, shfmt
# does not read .editorconfig.
run_shfmt() {
  shfmt --binary-next-line --indent=2 "$@"
}

# A script with a main: main is the last function, and main "$@" is the last line.
shell_layout_findings() {
  awk '
    FNR == 1 { if (NR > 1) report(); file = FILENAME; has_main = 0; last_function = ""; last_line = "" }
    /^(function[[:space:]]+)?[A-Za-z_][A-Za-z0-9_:-]*[[:space:]]*\(\)/ {
      name = $0
      sub(/^function[[:space:]]+/, "", name)
      sub(/[[:space:]]*\(.*/, "", name)
      last_function = name
      if (name == "main") has_main = 1
    }
    !/^[[:space:]]*(#|$)/ { last_line = $0 }
    END { if (NR > 0) report() }
    function report() {
      if (!has_main) return
      if (last_function != "main") printf "  %s: `%s` comes after `main`: main is the last function\n", file, last_function
      if (last_line != "main \"$@\"") printf "  %s: the last line is not `main \"$@\"`\n", file
    }
  ' "$@"
}

# The shell scripts in git, without the generated files, the Gradle wrapper,
# which Gradle writes, and the folders of HARDENING_SHELL_EXCLUDE. The names
# end with a NUL.
shell_scripts() {
  local excluded file folder
  local -a pathspecs=(.)
  excluded="$(mise config get --file "${PROJECT_PATH}/mise.toml" env.HARDENING_SHELL_EXCLUDE 2>/dev/null || true)"
  for folder in ${excluded}; do
    pathspecs+=(":(exclude)${folder}")
  done
  while IFS= read -r -d '' file; do
    if [[ "${file##*/}" == gradlew ]]; then
      continue
    fi
    if is_shell_script "${PROJECT_PATH}/${file}" && ! is_generated "${PROJECT_PATH}/${file}"; then
      printf '%s\0' "${file}"
    fi
  done < <(git -C "${PROJECT_PATH}" ls-files -z -- "${pathspecs[@]}")
}

# mise does not update the clone of a git include, so the tasks do it, once
# for each command. After a pull, the task runs again with the new code.
update_clone() {
  if [[ -n "${HARDENING_UPDATED:-}" || "${HARDENING_PATH}" != */remote-git-tasks-cache/* ]]; then
    return
  fi
  export HARDENING_UPDATED=1
  if ! pull_clone "${HARDENING_PATH}"; then
    return
  fi
  echo "hardening: Hardening moved to $(git -C "${HARDENING_PATH}" rev-parse --short HEAD)." >&2
  exec "$0" "$@"
}

uses_flutter() {
  grep --quiet --extended-regexp '^[[:space:]]+sdk:[[:space:]]*flutter' "${PROJECT_PATH}/pubspec.yaml" 2>/dev/null
}

# The keys out of order in one workflow, one line each: the keys of each map,
# then the jobs by the depth of their needs. yq gives the keys, awk the order.
# The workflows in git. The names end with a NUL.
workflow_files() {
  git -C "${PROJECT_PATH}" ls-files -z -- '.github/workflows/*.yml' '.github/workflows/*.yaml'
}

workflow_order_findings() {
  local file="$1"
  {
    # $p is a variable of yq, not of the shell.
    # shellcheck disable=SC2016
    yq '.. | select(tag == "!!map") | (path | join("/")) as $p | keys | .[] | ["key", $p, ., line] | @tsv' \
      "${PROJECT_PATH}/${file}"
    yq '.jobs // {} | to_entries | .[] | ["job", .key, ((.value.needs // []) | [] + . | join(" ")), (.key | line)] | @tsv' \
      "${PROJECT_PATH}/${file}"
  } | awk -F '\t' -v file="${file}" '
    function report(line, message) { printf "  %s:%s: %s\n", file, line, message }
    $1 == "key" && $2 == "jobs" { next }
    $1 == "key" && $2 == "" && jobs_seen { report($4, "`" $3 "` comes after `jobs`: jobs is the last key") }
    $1 == "key" && $2 == "" && $3 == "jobs" { jobs_seen = 1; next }
    $1 == "key" {
      if ($2 in last && last[$2] > tolower($3)) report($4, "`" $3 "` comes before `" shown[$2] "`")
      last[$2] = tolower($3)
      shown[$2] = $3
      next
    }
    {
      level = 0
      count = split($3, needs, " ")
      for (n = 1; n <= count; n++) {
        if (!(needs[n] in levels)) { report($4, "job `" $2 "` goes after `" needs[n] "`, which it needs"); continue }
        if (levels[needs[n]] + 1 > level) level = levels[needs[n]] + 1
      }
      levels[$2] = level
      if (seen && (previous > level || (previous == level && previous_name > tolower($2)))) {
        report($4, "job `" $2 "` comes before `" previous_shown "`: jobs go by their needs, then by name")
      }
      seen = 1
      previous = level
      previous_name = tolower($2)
      previous_shown = $2
    }
  '
}

# The file to change for a workflow file: itself, or the source of a gh aw
# lock file. Nothing for another generated file. The source must be in git,
# as in the CI.
workflow_source() {
  local file="$1"
  local source="${file%.lock.yml}.md"
  if [[ "${file}" == *.lock.yml ]] \
    && git -C "${PROJECT_PATH}" ls-files --error-unmatch -- ":(literal)${source}" >/dev/null 2>&1; then
    echo "${source}"
    return
  fi
  if ! is_generated "${PROJECT_PATH}/${file}"; then
    echo "${file}"
  fi
}

# The Gradle wrapper properties of the project, one on each line.
wrapper_properties() {
  git -C "${PROJECT_PATH}" ls-files -- ':(glob)**/gradle/wrapper/gradle-wrapper.properties'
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
