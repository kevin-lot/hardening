# Hardening: notes for Claude

Hardening makes the rules of `~/Documents/dev/CLAUDE.md` checkable by tools,
for every project. That file stays the source of the rules: this repository
only checks them.

## Layout

- One folder for each language: `dart/` (an analyzer plugin), `kotlin/` (a
  ktlint rule set), later `rust/`, `shell/`, `github-actions/`.
- In each language: the rules of the conventions in `rules/`, with the same
  names. Kotlin adds the layout rules in `layout/`: `dart format` does that
  for Dart.
- The rules skip generated files: a name or folder of the language first,
  then a comment with one of the marks `GENERATED`, `DO NOT EDIT` or
  `DO NOT MODIFY`.
- `mise-tasks/check` runs every check, here and in the CI.

## Rules

- Each rule names the rule of `~/Documents/dev/CLAUDE.md` that it checks,
  in its doc comment and in the table of README.md. The README of the
  language tells what the rule checks.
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
- Commands: `mise run check`, or in `dart/`: `dart test`, `dart analyze`.

## Kotlin

- The rule set follows the ktlint of `mise.toml`: change it there and in
  `kotlin/build.gradle.kts` together, then
  `./gradlew dependencies --write-locks`.
- A fix of sorted-arguments sorts only values that run no code: Kotlin runs
  the arguments in the order of the source.
- The Kotlin part of `.editorconfig` is the reference for the projects:
  some rules replace a standard rule that it disables.
- Commands: `mise run check`, or in `kotlin/`: `./gradlew test jar`, then
  `ktlint --format --ruleset=build/libs/hardening-ktlint.jar` on the files
  a change touches.

## Memory

The memory of this project is in `.memory/`, at the root of the main checkout. Git ignores it.

@.memory/MEMORY.md

- Write each memory about this project in `.memory/`, not in the memory of the session.
- Do not write a memory about this project in the memory of another project.
