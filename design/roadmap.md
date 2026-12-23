# Roadmap

Only what is not started. Remove an item when its work starts.

## The control tower in the CI of Hardening

- The agent reads the repeated review findings and proposes a new rule with its tests.
- `local:hardening:audit-github` on a schedule, with a token that reads the settings of each
  repository.

## The same rules in each language

In this order. A rule for all the languages is one general rule, not one rule for each language.

1. The aliases: `typealias` of Kotlin and `type` of Rust name only a function type, as the `typedef`
   of Dart. The three make no type.
2. No group of values without a name: `Pair` and `Triple` of Kotlin and the tuples of Rust, as the
   records of Dart.
3. A tool for the comments of 2 lines or less in Rust. The rule exists, and the review checks it.
4. Typed errors in Dart and Kotlin, as in Rust.
5. No forced value: `!` of Dart and `!!` of Kotlin, as `unwrap` of Rust.

## Tool rules

Write a tool rule only when the error is frequent and a tool can decide it.
Leave the other errors to the agent: the tool index shows `none` for their rule.

Write the rule in the linter that the language already uses. One program that
reads all the languages costs too much.

- Shell: an ast-grep rule for the long options, with the BSD exceptions.
  ast-grep is for simple bans, with a `fix`. Do not use it to sort with
  exceptions: that needs a plugin.
- Rust: a fix for the order and for a simple `else` in `tools/rust`, which only reports them.
- Kotlin: the Analysis API of Kotlin in `tools/kotlin`, only for a rule that needs the types, as a
  `when` without `else` on an enum or a sealed class.
- Kotlin: `expression_body` in `tools/kotlin` again: a block with one `return` becomes `= x`,
  when it fits on one line. The layout already does the opposite for a line that is too long.
