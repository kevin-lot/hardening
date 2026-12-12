# Hardening: notes for Claude

Hardening makes other projects stricter, for the style and for the
security. The rules are in the prompt folder
`prompts/apply-guidelines/rules/`, one file for each rule.
The design docs are listed in `design/DESIGN.md`. Before you change the
managed blocks or the prompts, read the decisions there.

## Rules

- Each tool rule names the file of `prompts/apply-guidelines/rules/` that it checks, in its doc
  comment. That file names the tool rule in its `check` list, and tells what the
  rule checks.
- A new rule file goes in `prompts/apply-guidelines/rules/`: `mise run hardening:prompt` joins each file
  of the folder. The README of Hardening only links to that folder: do not list the rules there.
  The template of a rule file is `design/rule-template.md`.
- The models of the workflows are in `prompts/align-workflows/models/`. Change a workflow of all the
  projects there first, then run `mise run hardening:prompt align-workflows --model <model>` in
  each project.
- Check only what a tool can decide. Leave the judgement to a review: "tell
  why, not what", ASD-STE100, the reason of a business order.
- An exception is an ignore comment with the reason, for example
  `// ignore: hardening/sorted_arguments` and the order it keeps.
- Each rule has tests: one good and one bad example at least, and one for
  each exception.
- A fix changes only the order or the layout. It never changes the
  behaviour, or it is not offered.

## Dart

- The plugin follows the Dart SDK: `analyzer` moves in lockstep with
  `analysis_server_plugin`. Upgrade them together.
- Commands: `mise run check`, or in `tools/dart/`: `dart test`, `dart analyze`.

## Kotlin

- The rule set follows the ktlint of `mise.toml`: change it there, in
  `tools/kotlin/build.gradle.kts` and in the `#MISE tools=` headers of
  `tasks/hardening/` together, then
  `./gradlew dependencies --write-locks`.
- A fix of sorted-arguments sorts only values that run no code: Kotlin runs
  the arguments in the order of the source.
- The Kotlin part of `.editorconfig` is the reference for the projects:
  some rules replace a standard rule that it disables.
- Commands: `mise run check`, or in `tools/kotlin/`: `./gradlew test jar`, then
  `ktlint --format --ruleset=build/libs/hardening-ktlint.jar` on the files
  a change touches.

## Rust

- `tools/rust/` is `order-check`, a tool on `syn`. It reports the code that
  is out of order, and never changes the code.
- Commands: `mise run check`, or in `tools/rust/`: `cargo test --locked`,
  `cargo clippy --all-targets --locked`.

## Memory

@.memory/MEMORY.md
