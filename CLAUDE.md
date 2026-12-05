# Hardening: notes for Claude

Hardening makes the rules of `~/Documents/dev/CLAUDE.md` checkable by tools,
for every project. That file stays the source of the rules: this repository
only checks them.

## Layout

- One folder for each language: `dart/` (an analyzer plugin), later
  `rust/`, `shell/`, `github-actions/`.
- `mise-tasks/check` runs every check, here and in the CI.

## Rules

- Each rule names the rule of `~/Documents/dev/CLAUDE.md` that it checks,
  in its doc comment and in the README.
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

## Memory

The memory of this project is in `.memory/`, at the root of the main checkout. Git ignores it.

@.memory/MEMORY.md

- Write each memory about this project in `.memory/`, not in the memory of the session.
- Do not write a memory about this project in the memory of another project.
