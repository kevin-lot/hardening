---
id: kotlin-layout
level: HARD_STYLE
languages: [kotlin]
paths: ["**/*.kt", "**/*.kts"]
check: [kotlin:ktfmt]
---

# Kotlin layout

The layout of Kotlin is the layout of ktfmt, in the style of kotlinlang.org, at 140 columns. The
Kotlin tool of Hardening first removes the choices of the author, so one code has one layout:

- A list or an expression on more lines goes on one line when it fits.
- ktfmt adds a trailing comma where it cuts a list, and removes it where it does not.
- ktfmt cuts a lambda where it needs to, and joins it where it fits.
- The lines of one sentence in `//` comments are joined, and ktfmt cuts them again at 140 columns.
  A line that ends with `.`, `:`, `!`, `?`, `;` or `)` stays apart, as a line that starts a list.
- A KDoc paragraph goes on one line when it fits.
- The blank lines between the statements and the declarations stay.

## Tool rules

| Tool | What it does |
|---|---|
| `ktfmt` | The layout, in the Kotlin tool of Hardening, after its rules. |

## Reason

One layout for each construct: the reader and the diff see only the real changes.

## Fix

Run `mise run hardening:fix-code` on the project.

## Exceptions

- A generated file: the Kotlin tool does not read it.
- Copied code and test data: their paths go in `HARDENING_KOTLIN_EXCLUDE`, in the `[env]` of
  `mise.toml`, with a reason on the line above, as `"*/upstream/* */testData/*"`. The Kotlin tool
  does not read them, for all its rules.
- A jbang script, which starts with `///usr/bin/env jbang`: it keeps its layout. ktfmt would put a
  space after the `//` of its directives, and jbang would not read them.

The layout of ktfmt has no other exception.

## When in doubt

Ask the user when the layout of ktfmt makes the code harder to read.
