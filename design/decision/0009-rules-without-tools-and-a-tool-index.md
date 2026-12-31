# 0009. Rules without tools, and a tool index
- Date: 2026-12-18
- Status: draft

## Context

The control tower copies the rules into each project, in `.claude/rules/apply-guidelines-generated/`
(decision 0006). Claude reads these copies when it writes the code of the project.

Before this decision, a rule named its tools:

- The key `check` of its front matter, for example `check: [rust:order-check]`.
- Its text, for example "`order-check` reports each `if let`" or "Run `mise run
  hardening:fix-code`".

Since decision 0006, Hardening runs its tools on the projects. A project does not have
`order-check`, the Kotlin tool or the Dart plugin. So the copy named tools that did not exist in
the project. Claude could not run them, and the text was noise.

`check: []` marked a rule without a tool.

## Decision

### A rule tells only the code

- The front matter of a rule has no key `check`.
- The text of a rule names no tool of Hardening: no `check-rust-rules`, no `hardening:check-code`, no
  rule id of a tool, except in the comment that turns the rule off, as
  `@Suppress("hardening:declaration_order")`.
- The `Fix` section tells how to fix the code by hand.
- The tools of the project stay in the text when the rule sets them: clippy, `mise lock`.

### A marker in the code of the tool

The code that checks a rule, and a task that the sync copies for a rule, has one line for each rule,
below its doc comment:

```kotlin
/** Sorts the functions of a file and of a class. */
// hardening-rule: order-kotlin
class SortedFunctionsRule : HardeningRule(ruleName = RuleName("sorted_functions")) {
```

In shell, the line starts with `#`. The line has one strict form, so a `git grep` finds it:
`^[[:space:]]*(//|#) hardening-rule: [a-z0-9-]+$`. The tests of the tools do not count.

The Kotlin tool and the Dart plugin read the marker as a directive: it does not count in the
lines of a comment, and the layout keeps it on its line.

### A tool index in Hardening only

`mise run local:sync-repos --repo hardening` writes `.claude/rules/tool-index.md` after the copies
of the rules. It reads the sources, not the copies: the markers in `mise-tasks/` and `tools/`, and
the rules of `prompts-export/apply-guidelines-generated/rules/`. Each rule gets one line, with the
files of its checks, or `none`.

The index is outside `.claude/rules/apply-guidelines-generated/`, so the projects do not get it.
Claude reads it in Hardening, when it changes a rule, a task or a tool.

`mise run local:check` fails when the index is not as the markers give it, and when a marker
names a rule that does not exist.

## Other options

| Option | Why we did not choose it |
|---|---|
| Keep `check` in the source, and remove it from the copies | Two forms of one rule. The link from the rule to the tool is written by hand, and nothing checks it. |
| A tool index written by hand | One more list of the rules. It becomes wrong at the first change of a tool. |
| The path of the rule file in the doc comment | The prose of a comment changes. A strict marker is easy to find and to check. |
| A match from the name of the file to the rule | `SortedFunctionsRule.kt` does not tell `order-kotlin`. The name is not a contract. |

## Consequences

- A new rule has no key `check`. The template does not have it.
- A new check has the marker of its rule, below its doc comment. Without the marker, the index
  shows `none` for the rule.
- `mise run local:sync-repos --repo hardening` writes the index again after a change of a marker or
  of a rule.
- The exceptions of a rule still name the keys of the project: `HARDENING_SKIP`,
  `HARDENING_KOTLIN_EXCLUDE`, `HARDENING_SHELL_EXCLUDE`. To move them to the list of the projects is open.
