# The format, the lints of clippy and the order of the Rust code.
# A task sources it after common.sh.
# shellcheck shell=bash

# The methods that hide a choice, as clippy.toml names them (rule visible-choice).
readonly -a HIDDEN_CHOICES=(
  bool::then
  bool::then_some
  core::option::Option::map_or
  core::option::Option::map_or_else
  core::option::Option::ok_or
  core::option::Option::ok_or_else
  core::option::Option::or_else
  core::option::Option::unwrap_or
  core::result::Result::map_or
  core::result::Result::map_or_else
  core::result::Result::ok
  core::result::Result::or_else
  core::result::Result::unwrap_or
)

readonly RUST_PATH="${HARDENING_PATH}/tools/rust"

# Moves the code that is not in order, and removes the simple `else` (rules no-else and order-rust). cargo
# fmt runs before: apply-rust-rules moves full lines. fix_rust_imports formats the code after it.
apply_rust_rules() {
  if ! is_skipped rust-layout; then
    format_rust
  fi
  run_rust_program apply-rust-rules
}

# Fails when a Rust file is not as format_rust writes it.
# hardening-rule: one-import
# hardening-rule: rust-layout
check_rust_format() {
  if is_skipped rust-layout; then
    return
  fi
  if ! format_rust --check; then
    fail "This Rust code is not in the format of cargo fmt, with one import on each line (rules one-import and rust-layout)."
  fi
}

# Fails when a lint of clippy goes against a rule: named-exit, no-else, no-forced-value or no-if-let.
# The lints of Cargo.toml do the check, in the CI of the project too.
# hardening-rule: named-exit
# hardening-rule: no-else
# hardening-rule: no-forced-value
# hardening-rule: no-if-let
check_rust_lints() {
  local key level
  if ! is_skipped no-forced-value; then
    # #[tokio::test] adds #[allow(clippy::expect_used)], which forbid refuses.
    if ! in_list "$(clippy_level expect_used)" "deny forbid"; then
      fail "Cargo.toml: set expect_used = \"deny\" in [workspace.lints.clippy] or [lints.clippy] (rule no-forced-value)."
    fi
    # With deny, an #[expect] in the code turns the lint off.
    if [[ "$(clippy_level unwrap_used)" != forbid ]]; then
      fail "Cargo.toml: set unwrap_used = \"forbid\" in [workspace.lints.clippy] or [lints.clippy] (rule no-forced-value)."
    fi
    for key in allow-expect-in-tests allow-unwrap-in-tests; do
      if [[ "$(yq --input-format=toml --output-format=yaml ".\"${key}\" | ... comments = \"\"" "${PROJECT_PATH}/clippy.toml" 2>/dev/null)" != true ]]; then
        fail "clippy.toml: set ${key} = true. A test fails with a panic (rule no-forced-value)."
      fi
    done
  fi
  if ! is_skipped no-else; then
    check_rust_lints_of_no_else
  fi
  # single_match is on by default, and asks for if let.
  if ! is_skipped no-if-let && [[ "$(clippy_level single_match)" != allow ]]; then
    fail "Cargo.toml: set single_match = \"allow\". It asks for if let (rule no-if-let)."
  fi
  if is_skipped named-exit; then
    return
  fi
  # question_mark is on by default, and asks for a ? without its name.
  if [[ "$(clippy_level question_mark)" != allow ]]; then
    fail "Cargo.toml: set question_mark = \"allow\". It asks for a ? alone (rule named-exit)."
  fi
  # restriction turns on question_mark_used, which refuses each ?.
  level="$(clippy_level question_mark_used)"
  if [[ -z "${level}" ]]; then
    level="$(clippy_level restriction)"
  fi
  if in_list "${level}" "deny forbid warn"; then
    fail "Cargo.toml: set question_mark_used = \"allow\". It refuses each ? (rule named-exit)."
  fi
}

# Fails when a lint of clippy asks for code that rule no-else refuses.
check_rust_lints_of_no_else() {
  local level
  # pedantic turns on manual_let_else, which asks for let … else.
  level="$(clippy_level manual_let_else)"
  if [[ -z "${level}" ]]; then
    level="$(clippy_level pedantic)"
  fi
  if in_list "${level}" "deny forbid warn"; then
    fail "Cargo.toml: set manual_let_else = \"allow\". It asks for let … else (rule no-else)."
  fi
  # needless_return is on by default, and refuses the return at the end of a function.
  if [[ "$(clippy_level needless_return)" != allow ]]; then
    fail "Cargo.toml: set needless_return = \"allow\". It refuses the last return (rule no-else)."
  fi
}

# Checks the Rust files of git with check-rust-rules.
check_rust_rules() {
  run_rust_program check-rust-rules
}

# The level of a clippy lint in the Cargo.toml of a folder, by default the one of the project: its value,
# or the level of its table, without its comments. Empty when the lint is not set.
clippy_level() {
  yq --input-format=toml --output-format=yaml \
    "(.workspace.lints.clippy.$1 // .lints.clippy.$1 // \"\") | (.level // .) | ... comments = \"\"" \
    "${2:-${PROJECT_PATH}}/Cargo.toml" 2>/dev/null || true
}

# Fails when rustfmt.toml does not give the lines of the arguments, of the elements and of the parameters, or when
# clippy.toml refuses the functions that this layout makes longer.
# hardening-rule: one-argument-per-line
check_rust_arguments() {
  if is_skipped one-argument-per-line; then
    return
  fi
  # Without it, cargo fmt takes 60 % of the width of a line.
  check_rust_setting rustfmt.toml one-argument-per-line array_width 40
  check_rust_setting rustfmt.toml one-argument-per-line fn_call_width 40
  check_rust_setting rustfmt.toml one-argument-per-line fn_params_layout Vertical
  check_rust_setting rustfmt.toml one-argument-per-line short_array_element_width_threshold 0
  # One argument on each line makes a function up to two times longer. The default of Clippy is 100.
  check_rust_setting clippy.toml one-argument-per-line too-many-lines-threshold 200
}

# Fails when clippy.toml accepts a method that hides a choice, or when a lint of Cargo.toml goes against the rule.
# hardening-rule: visible-choice
check_rust_choices() {
  local folder_path level method missing refused
  if is_skipped visible-choice; then
    return
  fi
  while IFS= read -r folder_path; do
    # An entry is a path, or a table with a path.
    refused="$(yq --input-format=toml --output-format=yaml \
      '.["disallowed-methods"][] | (select(tag == "!!map") | .path) // . | ... comments = ""' \
      "$(nearest_file "${folder_path}" clippy.toml .clippy.toml)" 2>/dev/null || true)"
    missing=""
    for method in "${HIDDEN_CHOICES[@]}"; do
      if ! in_list "${method}" "${refused}"; then
        missing+=" ${method}"
      fi
    done
    if [[ -n "${missing}" ]]; then
      fail "clippy.toml: add to disallowed-methods:${missing} (rule visible-choice)."
    fi
    # By default, it gives only a warning.
    if ! in_list "$(clippy_level disallowed_methods "${folder_path}")" "deny forbid"; then
      fail "Cargo.toml: set disallowed_methods = \"deny\" in [workspace.lints.clippy] or [lints.clippy] (rule visible-choice)."
    fi
    # pedantic turns on map_unwrap_or, which asks for map_or.
    level="$(clippy_level map_unwrap_or "${folder_path}")"
    if [[ -z "${level}" ]]; then
      level="$(clippy_level pedantic "${folder_path}")"
    fi
    if in_list "${level}" "deny forbid warn"; then
      fail "Cargo.toml: set map_unwrap_or = \"allow\". It asks for map_or (rule visible-choice)."
    fi
  done < <(package_folders Cargo.toml)
}

# Fails when rustfmt.toml or clippy.toml does not give the value of a setting. The arguments are the file, the rule,
# the setting and its value. cargo fmt and Clippy read the nearest file above the code.
check_rust_setting() {
  local expected file="$1" found folder_path rule="$2" setting="$3" value="$4"
  expected="${value}"
  # TOML has a text between quotes, and a number without them.
  if [[ ! "${value}" =~ ^[0-9]+$ ]]; then
    expected="\"${value}\""
  fi
  while IFS= read -r folder_path; do
    found="$(yq --input-format=toml --output-format=yaml ".\"${setting}\" | ... comments = \"\"" \
      "$(nearest_file "${folder_path}" "${file}" ".${file}")" 2>/dev/null || true)"
    if [[ "${found}" != "${value}" ]]; then
      fail "${file}: set ${setting} = ${expected} (rule ${rule})."
    fi
  done < <(package_folders Cargo.toml)
}

# Fails when rustfmt.toml does not give the width of a line.
# hardening-rule: line-width
check_rust_width() {
  if is_skipped line-width; then
    return
  fi
  check_rust_setting rustfmt.toml line-width max_width "${LINE_WIDTH}"
}

# Writes `use a;` in place of `use a::{self};`, which cargo fmt gives and clippy refuses. check-rust-rules
# gives the lines: the same text in a string or in a macro stays. cargo fmt writes the full layout, so
# nothing runs without rule rust-layout.
fix_rust_imports() {
  local finding output status=0
  if is_skipped rust-layout; then
    return
  fi
  format_rust
  output="$(check_rust_rules 2>&1)" || status=$?
  # 1 means findings. More is an error of the tool or of its build.
  if ((status > 1)); then
    fail "${output}"
  fi
  while IFS= read -r finding; do
    if [[ "${finding}" =~ ^(.+):([0-9]+):\ list\ of\ imports ]]; then
      sed --in-place --regexp-extended \
        "${BASH_REMATCH[2]}"'s/^( *(pub(\([^)]*\))? )?use .*)::\{self( as [A-Za-z0-9_#]+)?\};/\1\4;/' \
        "${BASH_REMATCH[1]}"
    fi
  done <<<"${output}"
  # Sorts the new lines.
  format_rust
}

# Formats all the packages of the project, with one import on each line (rule one-import). cargo fmt
# takes no file: it reads the edition of each package. A stable rustfmt accepts imports_granularity
# only on the command line, not in rustfmt.toml.
format_rust() {
  local folder_path status=0
  local -a folder_paths=() options=()
  mapfile -t folder_paths < <(package_folders Cargo.toml)
  if ! is_skipped one-import; then
    options=(--config imports_granularity=Item)
  fi
  for folder_path in "${folder_paths[@]}"; do
    (cd "${folder_path}" && cargo fmt --all "$@" -- "${options[@]}") || status=1
  done
  return "${status}"
}

# Runs a program of tools/rust on the Rust files of git, with the active rules only.
run_rust_program() {
  local program="$1" rules
  local -a files=()
  mapfile -d '' -t files < <(written_rust_files)
  if ((${#files[@]} == 0)); then
    return
  fi
  rules="$(active_rules)"
  cargo run --bin="${program}" --locked --manifest-path="${RUST_PATH}/Cargo.toml" --quiet -- "--rules=${rules// /,}" "${files[@]}"
}

# The Rust files of git that a person wrote: not the generated ones, and not those that git has but
# the disk does not. The names end with a NUL.
written_rust_files() {
  local file
  while IFS= read -d '' -r file; do
    if [[ -f "${file}" ]] && ! is_generated "${file}"; then
      printf '%s\0' "${file}"
    fi
  done < <(git ls-files -z -- '*.rs')
}
