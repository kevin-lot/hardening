---
id: kotlin-layout
level: HARD_STYLE
languages: [kotlin]
paths: ["**/*.kt", "**/*.kts"]
check: [ktlint:hardening:*]
---

# Kotlin layout

Use the style of ktlint (`ktlint_official`, 140 columns), the rule set of
Hardening, and the Kotlin part of its `.editorconfig`. Each construct has
one layout:

- What fits on one line is on one line: an argument list, an operator
  expression, a chain, an expression body, and a branch of a `when`.
- A chain that does not fit: each `.` and `?.` starts a line.
- An expression body that does not fit: a block with a `return`.
- A branch of a `when` that does not fit: a block. There is no blank line
  between the branches.
- An elvis on more than one line is a jump: `?:` is alone on its line,
  between its operands.

## Tool rules

| Rule | What it checks | Standard rule that it replaces |
|---|---|---|
| `hardening:argument-list` | An argument list that fits on one line is on one line. | |
| `hardening:binary-expression` | An expression with operators that fits on one line is on one line. | |
| `hardening:chain-wrapping` | A chain that does not fit on one line has one link on each line. | `chain-method-continuation` |
| `hardening:expression-body` | A block body becomes `= x` only when it fits on the line. | `function-expression-body` |
| `hardening:standard-argument-list-wrapping` | The check of the standard rule. A call in a string stays as it is. | `argument-list-wrapping` |
| `hardening:standard-chain-wrapping` | The check of the standard rule. An elvis on more than one line has `?:` alone on its line. | `chain-wrapping` |
| `hardening:standard-indent` | The check of the standard rule. It accepts the elvis of `hardening:standard-chain-wrapping`. | `indent` |
| `hardening:standard-string-template-indent` | The check of the standard rule. It runs only with `hardening:standard-indent`. | `string-template-indent` |
| `hardening:when-entry` | A branch of a `when` that does not fit on one line is a block. There is no blank line between the branches. | `blank-line-between-when-conditions`, `when-entry-bracing` |

## Reason

One layout for each construct: the reader and the diff see only the real
changes.

## Fix

Run `mise run hardening:fix-code` on the project.

## Exceptions

To turn a layout rule off, use the `.editorconfig` of the project, with a
reason, and enable the standard rule that it replaces. The README of
Hardening tells how ("Disable a rule").

## When in doubt

Ask the user when ktlint and this rule do not agree.
