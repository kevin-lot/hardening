# Update the dependencies

## Goal

The tools and the dependencies of the project are at their last version, and no known vulnerability
with a fix stays.

## Result

- One commit for each update, with its lock file. `mise run local:check` passes at each commit.
- An update that cannot pass is undone, and the next one goes on.
- The text of the pull request lists each update, each dependency left out with the reason, and each
  advisory with no fix.

## How to work

Read the coding rules in `.claude/rules/apply-guidelines-generated/` before you change code. When an
update breaks the code, read the changes of the dependency in its source, fix the code, and add a
test when the behaviour can change.

1. The tools. For each tool in the `[tools]` of `mise.toml`, run `mise latest <tool>`. A version
   with a vendor or a major line keeps it: `mise latest java@temurin-25` for `temurin-25.0.5`. A
   version keeps its channel: skip a `beta` or `pre` version of a `stable` tool. If this version is
   newer, write it in `mise.toml`, then run `mise lock --platform linux-x64 <tool>` (the checksums
   of `mise.lock`), `mise install` and the check. The message is `build(deps): <tool> <version>`.
   The tool argument keeps the other tools as they are: without a token, their checks of the GitHub
   API reach its limit.
2. The dependencies: the section below for the language of the project.
3. The advisories, only when the project has the task `generated:hardening:audit`: run it. For each vulnerability that has a fixed
   version, update the dependency. The message is `fix(deps): <name> <version> (<advisory ID>)`. If an
   accepted advisory does not apply anymore, remove it from `osv-scanner.toml`.

## Limits

- Do not add an accepted advisory. Do not change an `effectiveUntil` date: when it is past, start the
  text of the pull request with the title "Advisories to review" and list the advisory there.
- Do not change `mise-tasks/`.
