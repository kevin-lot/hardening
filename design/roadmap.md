# Roadmap

Only what is not started. Remove an item when its work starts.

## The control tower in the CI of Hardening

- The agent reads the repeated review findings and proposes a new rule with its tests.
- `local:hardening:audit-github` on a schedule, with a token that reads the settings of each
  repository.

## The same rules in each language

In this order. A rule for all the languages is one general rule, not one rule for each language.
Each one comes with its check in the tool of each language.

1. Typed errors in Kotlin, as in Dart and Rust: a `Result` of the project. Its name is not `Result`:
   the one of Kotlin takes any `Throwable`.
2. No forced value: `!` of Dart and `!!` of Kotlin are forbidden, with no exception, as `unwrap` of
   Rust. The rule gives the forms that replace them: an early return on `null`, a pattern, `??`,
   `?:`.

## Written rules without a tool

The rule exists, but only the review checks it. Write its check in the tool of the language.

| Rule | What a tool can check | Dart | Kotlin | Rust |
|---|---|---|---|---|
| `value-objects` | A name that ends with `Id` or `_id` has the type of a number or of a text. | to do | to do | to do |
| `typed-errors` | A `catch` has no type, or the type is `Exception`, `Throwable` or an `Error`. | done | to do | |
| `typed-errors` | The error of a `Result` is a `String`, a `&str`, a `Box<dyn Error>` or an `anyhow::Error`. | | | to do |
| `short-comments` | A comment has more than 2 lines. | done | done | to do |
| `order` | The cases of a `switch` or a `when` that cannot overlap are not sorted. | to do | to do | done |
| `shell` | An option is short, or the options are not in alphabetical order. An ast-grep rule, with the BSD exceptions. | | | |

A tool cannot decide the rest: if a comment tells why, if a value has a constraint, if a name is
clear.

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
