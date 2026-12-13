---
id: no-else
level: HARD_STYLE
languages: [all]
paths: ["**/*"]
check: [dart:hardening/no_else, hardening:check-code, ktlint:hardening:no-else, rust:order-check]
---

# No else

Do not write `else` after an `if` statement. Leave early in the `if`
branch, then write the main path. Use guard clauses and early returns.

In Rust, do not write `let … else`. Write a `match` that names each case:
`None => return false`, then `Some(x) => x`. To return only `None` or the
error, see [named-exit.md](named-exit.md). The clippy lint `manual_let_else`
asks for `let … else`, so the project allows it.

## Reason

The main path stays at the left margin. The reader sees the special cases
first, and each case ends where it starts.

## Fix

Put `return`, `continue` or `break` at the end of the `if` branch. Then move
the `else` branch after the `if`. In Dart, the fix of the plugin does this
when the `if` branch already leaves.

In Rust, `order-check` reports each `let … else`, and `hardening:check-code`
reports a `manual_let_else` that is not `allow`. Set it in `Cargo.toml`:
`manual_let_else = "allow"`, in `[workspace.lints.clippy]` or
`[lints.clippy]`.

## Exceptions

An `if` that gives a value keeps its `else`. For example, a Kotlin `if`
expression or a Dart `if` in a collection.

## When in doubt

Ask the user when a guard clause makes the code longer or less clear.
