# Hardening: notes for Claude

Hardening makes other projects stricter, for the style and for the
security. The design is in `docs/architecture.md`. The rules are in the skill
`skills/hardening/`. `~/Documents/dev/CLAUDE.md` imports its `rules/index.md`.

## Layout

- `skills/hardening/`: the skill that the projects load. `rules/` in it has
  one rule in each file, from `rules/TEMPLATE.md`. `rules/index.md` imports
  them. `.claude/skills/hardening` is a link to it. `hardening:update` copies
  the skill into each project.
- A link in the skill stays in the skill folder: the copy has only this
  folder.
- `tools/`: one folder for each language: `tools/dart/` (an analyzer
  plugin), `tools/kotlin/` (a ktlint rule set), later `rust/`, `shell/`.
- `tasks/`: the mise tasks that the projects include. `mise-tasks/`: the
  tasks of Hardening itself. Never put a task for the projects there.
- In each language: the rules of the conventions in `skills/hardening/rules/`, with the same
  names. Kotlin adds the layout rules in `layout/`: `dart format` does that
  for Dart.
- The rules skip generated files: a name or folder of the language first,
  then a comment with one of the marks `GENERATED`, `DO NOT EDIT` or
  `DO NOT MODIFY`.
- `mise-tasks/check` runs every check, here and in the CI.
  `mise run test-tasks` tests the tasks of `tasks/` on temporary projects.
- The tasks of `tasks/` run in bash 3.2 (macOS): no `mapfile`, no
  `sed -i` without a suffix, no option of GNU only.

## Rules

- Each tool rule names the file of `skills/hardening/rules/` that it checks, in its doc
  comment and in the table of README.md. The README of the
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

## Memory

The memory of this project is in `.memory/`, at the root of the main checkout. Git ignores it.

@.memory/MEMORY.md

- Write each memory about this project in `.memory/`, not in the memory of the session.
- Do not write a memory about this project in the memory of another project.
