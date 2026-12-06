# Hardening for Kotlin

Hardening for Kotlin is a rule set for
[ktlint](https://pinterest.github.io/ktlint/). ktlint formats the code and
runs these rules.

The rules do not check generated files. A file is a generated file when one
of these conditions is true:

- It is in a `build/generated/` folder.
- A comment in its first 10 lines has `GENERATED`, `DO NOT EDIT` or
  `DO NOT MODIFY`.

## Convention rules

| Rule | What it checks |
|---|---|
| `hardening:declaration-order` | The declarations of a file and of a class are in the order of [decision 0001](../../docs/decisions/0001-kotlin-declaration-order.md). The fix moves only what cannot change the behaviour. |
| `hardening:no-else` | An `if` statement has no `else`. An `if` that gives a value keeps its `else`. |
| `hardening:no-infix-declaration` | No `infix` function is declared. A call of an `infix` function of a library is permitted. |
| `hardening:short-comments` | A comment has 1 or 2 lines. The rule does not count code blocks. |
| `hardening:sorted-arguments` | The named arguments are in alphabetical order, without case. A call with a value that runs code is not checked. |
| `hardening:sorted-functions` | The functions of a file and of a class are in groups: `abstract`, public (with `open` and `override`), `internal`, `protected`, `private`. Each group is in alphabetical order, without case. The parameters order the overloads. |

## Layout rules

| Rule | What it checks | Standard rule that it replaces |
|---|---|---|
| `hardening:argument-list` | An argument list that fits on one line is on one line. | |
| `hardening:binary-expression` | An expression with operators that fits on one line is on one line. | |
| `hardening:chain-wrapping` | A chain that does not fit on one line has one link on each line. | `chain-method-continuation` |
| `hardening:expression-body` | A block body becomes `= x` only when it fits on the line. | `function-expression-body` |
| `hardening:standard-argument-list-wrapping` | It does the check of the standard rule. A call in a string stays as it is. | `argument-list-wrapping` |
| `hardening:standard-chain-wrapping` | It does the check of the standard rule. An elvis on more than one line has `?:` alone on its line. | `chain-wrapping` |
| `hardening:standard-indent` | It does the check of the standard rule. It accepts the elvis of `hardening:standard-chain-wrapping`. | `indent` |
| `hardening:standard-string-template-indent` | It does the check of the standard rule. It runs only with `hardening:standard-indent`. | `string-template-indent` |
| `hardening:when-entry` | A branch of a `when` that does not fit on one line is a block. There is no blank line between the branches. | `blank-line-between-when-conditions`, `when-entry-bracing` |

The [`.editorconfig`](../../.editorconfig) of Hardening disables each standard
rule that a rule of Hardening replaces.

## Use it

Install Hardening in the project: see the [README](../../README.md).
`mise run hardening:update` writes the Kotlin part of the `.editorconfig`
of Hardening into the `.editorconfig` of the project.
`mise run hardening:check` builds the rule set and checks the code.
`mise run hardening:fix` fixes the code.

## Disable a rule

Each time, write the reason in a comment on the line above.
`mise run hardening:check` fails when the reason is missing.

### In all the project

1. In `.editorconfig`, after the managed block, disable the rule of
   Hardening under a new `[*.{kt,kts}]` header:

   ```ini
   [*.{kt,kts}]
   # The DSL of this project needs one link on each line.
   ktlint_hardening_chain-wrapping = disabled
   ```

2. If the rule replaces a standard rule, enable the standard rule:

   ```ini
   ktlint_standard_chain-method-continuation = enabled
   ```

### In one part of the code

Write a `@Suppress` annotation:

```kotlin
// The months in calendar order: the picker shows them so.
@Suppress("ktlint:hardening:sorted-arguments")
```
