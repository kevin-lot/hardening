# Roadmap

Only what is not started. Remove an item when its work starts.

## The control tower in the CI of Hardening

The scheduled workflow of decision 0006: for each project of `repo.toml`, the sync, the fixes of
the tools, the agent with the prompt `apply-guidelines-generated`, `local:check` of the project,
then one pull request.

- The token: a GitHub App, or a personal access token, that writes in each project.
- One pull request for each project: the next pass updates its branch while it is open.
- The agent reads the repeated review findings and proposes a new rule with its tests.
- `local:hardening:audit-github` on a schedule, with a token that reads the settings of each
  repository.

## The CI of the projects

- Choose the native tools that the CI of a project keeps: clippy, the formatter, `dart analyze`.
  Each one that stays must accept the code of Hardening (decision 0007).
- `generated:hardening:audit` in the CI of the project, or in the control tower only.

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
