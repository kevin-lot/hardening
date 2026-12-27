# Roadmap

Only what is not started. Remove an item when its work starts.

## The control tower in the CI of Hardening

- The agent reads the repeated review findings and proposes a new rule with its tests.
- `local:hardening:audit-github` on a schedule, with a token that reads the settings of each
  repository.

## The same rules in each language

In this order. A rule for all the languages is one general rule, not one rule for each language.
Each one comes with its check in the tool of each language.

1. No `andThen` in Dart and Kotlin, and no `and_then` in Rust: the user does not want this form.
   First choose the form that replaces it, for example `?` in Rust and a `switch` in Dart. Then
   change the rule `option-chain`, which asks for `and_then` in place of `None => None`, and remove
   `andThen` from the `Result` of the projects.
2. When the rich errors of Kotlin (KEEP-0462) are stable: `Feed | NotFound` in place of
   `Outcome<Feed, FeedFailure>`.

## Tool rules

Hardening takes the strictest form of a rule. Write a tool rule when a tool can decide it. Leave the
other errors to the agent: the tool index shows `none` for their rule.

Write the rule in the linter that the language already uses. One program that
reads all the languages costs too much.

- ast-grep is for simple bans, with a `fix`. Do not use it to sort with exceptions: that needs a
  plugin.
- Rust: `local:fix-repos` moves the code that is not in order, and removes a simple `else`, as in
  Dart and Kotlin. Today `tools/rust` gives only the line: a person or the agent changes the code.
- Kotlin: the Analysis API of Kotlin in `tools/kotlin`, only for a rule that needs the types, as a
  `when` without `else` on an enum or a sealed class.
- Kotlin: `expression_body` in `tools/kotlin` again: a block with one `return` becomes `= x`,
  when it fits on one line. The layout already does the opposite for a line that is too long.
- Shell: check the options in the `run` steps of the workflows too. Today the check reads only the
  scripts.
