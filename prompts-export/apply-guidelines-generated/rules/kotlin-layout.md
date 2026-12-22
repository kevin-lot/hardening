---
id: kotlin-layout
level: HARD_STYLE
languages: [kotlin]
paths: ["**/*.kt", "**/*.kts"]
---

# Kotlin layout

- A list on more lines ends with a comma: parameters, arguments, type parameters, indices, the
  entries of an enum.
- A function or a constructor with 2 parameters or more has one parameter on each line.
- Each annotation of a declaration is on its own line. The annotation of a parameter or of a type
  stays in its line.

```kotlin
// Not good
@Test fun find(type: Type, scope: Scope) = 1

// Good
@Test
fun find(
    type: Type,
    scope: Scope,
) = 1
```

Follow the layout of the code around for the rest.

## Reason

One layout for each construct: the reader and the diff see only the real changes.

## Fix

Hardening applies these rules again in the project.

## Exceptions

- A generated file.
- Copied code and test data: their paths go in `HARDENING_KOTLIN_EXCLUDE`, in the `[env]` of
  `mise.toml`, with a reason on the line above, as `"*/upstream/* */testData/*"`.

## When in doubt

Ask the user when the layout makes the code harder to read.
