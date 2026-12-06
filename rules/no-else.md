---
id: no-else
level: HARD_STYLE
languages: [all]
paths: ["**/*"]
check: [dart:hardening/no_else, ktlint:hardening:no-else]
---

# No else

Do not write `else` after an `if` statement. Leave early in the `if`
branch, then write the main path. Use guard clauses and early returns.

## Reason

The main path stays at the left margin. The reader sees the special cases
first, and each case ends where it starts.

## Fix

Put `return`, `continue` or `break` at the end of the `if` branch. Then move
the `else` branch after the `if`. In Dart, the fix of the plugin does this
when the `if` branch already leaves.

## Exceptions

An `if` that gives a value keeps its `else`. For example, a Kotlin `if`
expression or a Dart `if` in a collection.

## When in doubt

Ask the user when a guard clause makes the code longer or less clear.
