# Roadmap

Only what is not started. Remove an item when its work starts.

## Tool rules

Write a tool rule only when the error is frequent and a tool can decide it.
Leave the other errors to the agent: the tool index shows `none` for their rule.

Write the rule in the linter that the language already uses. One program that
reads all the languages costs too much.

- Shell: an ast-grep rule for the long options, with the BSD exceptions.
  ast-grep is for simple bans, with a `fix`. Do not use it to sort with
  exceptions: that needs a plugin.
- Kotlin: the Analysis API of Kotlin in `tools/kotlin`, only for a rule that needs the types, as a
  `when` without `else` on an enum or a sealed class.
- Kotlin: `expression_body` in `tools/kotlin` again: a block with one `return` becomes `= x`,
  before ktfmt.

## A weekly agent for the rules

Each week, an agent brings each project closer to the rules, and opens a pull request that the
user reviews. An agent is not always right and does not always give the same result. But it
understands the code, and the distance to the rules becomes smaller each week. The tool rules stay
the strict part.

- It reads the prompt `apply-guidelines-generated`, in a gh aw workflow of each project. The model
  of this workflow goes in `prompts/align-workflows/models/`.
- It reads the repeated review findings and proposes a new rule with its
  tests.

## The control tower

- Decide how the CI of a project checks the rules: the projects have no include of Hardening, and
  only the copies of `audit`, `create-tag` and `create-release` run in their CI.
- Fix a project without a checkout: a clone in the CI that commits the fixes, pushes a branch and
  opens a pull request.
- Run the prompts on a project from the CI of Hardening: check out the project, run
  `local:sync-repos` on it, run Claude with the prompt, and open a pull request. Until then,
  `local:hardening:prompt` works on Hardening only.

## The GitHub settings

Run `local:hardening:audit-github` on a schedule. The weekly agent cannot do it: the token of the CI
cannot read these settings.
