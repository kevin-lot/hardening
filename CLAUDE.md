# Hardening: notes for Claude

Hardening makes other projects stricter, for the style and for the
security. The rules are in the skill
`skills/hardening/`. `~/Documents/dev/CLAUDE.md` imports its `rules/index.md`.
The design docs are listed in `design/DESIGN.md`. Before you change the
managed blocks or the skill, read the decisions there.

## Rules

- Each tool rule names the file of `skills/hardening/rules/` that it checks, in its doc
  comment. That file names the tool rule in its `check` list. The README of the
  language tells what the rule checks.
- A new rule file goes in `skills/hardening/rules/index.md`. The README of Hardening only
  links to that index: do not list the rules there.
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

The memory of this project is in `.memory/`, at the root of the main checkout. Git ignores it.

@.memory/MEMORY.md

- Write each memory about this project in `.memory/`, not in the memory of the session.
- Do not write a memory about this project in the memory of another project.
