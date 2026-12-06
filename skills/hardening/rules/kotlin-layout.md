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

## Reason

One layout for each construct: the reader and the diff see only the real
changes.

## Fix

Run `mise run hardening:fix` on the project.

## Exceptions

To turn a layout rule off, use the `.editorconfig` of the project, with a
reason. See `tools/kotlin/README.md` of Hardening.

## When in doubt

Ask the user when ktlint and this rule do not agree.
