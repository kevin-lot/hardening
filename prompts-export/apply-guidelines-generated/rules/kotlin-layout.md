---
id: kotlin-layout
level: HARD_STYLE
languages: [kotlin]
paths: ["**/*.kt", "**/*.kts"]
---

# Kotlin layout

The layout of Kotlin is the layout of ktfmt, in the style of kotlinlang.org, at 140 columns. Each
annotation of a declaration or of a parameter is on its own line. Hardening writes this layout
again in the project: do not spend time on the layout.

## Reason

One layout for each construct: the reader and the diff see only the real changes.

## Fix

None: Hardening writes the layout.

## Exceptions

- A generated file.
- A jbang script, which starts with `///usr/bin/env jbang`: it keeps its layout.
- Copied code and test data: their paths go in `HARDENING_KOTLIN_EXCLUDE`, in the `[env]` of
  `mise.toml`, with a reason on the line above, as `"*/upstream/* */testData/*"`.

## When in doubt

Ask the user when the layout of ktfmt makes the code harder to read.
