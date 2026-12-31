# 0008. One Kotlin tool: the rules and the layout of Hardening
- Date: 2026-12-22
- Status: draft

## Context

Before this decision, the Kotlin rules of Hardening were a plugin of detekt, with the format rules
of detekt and a managed file `detekt-hardening.yml` in each project. This had problems:

- Two tools in one: the format rules of detekt (a format engine that corrects the code) and the
  rules of Hardening. They do not agree: the plugin replaced 6 format rules, and the managed file
  turned off 5 more and 2 other rules of detekt.
- A project held a file of Hardening (`detekt-hardening.yml`), and Hardening wrote it.
- The plugin was a Gradle build: 1 min 40 s in the CI of Hardening, and a jar in `build/`.

The other languages of Hardening use the official formatter, plus the extensions of Hardening:
`dart format` and `tools/dart`, `rustfmt` and `tools/rust`. Kotlin has no official formatter.

The first form of the tool used ktfmt. ktfmt has almost no option: it needed code of Hardening
before it, to remove the choices of the author, and after it, to correct its own choices.

## Decision

### One tool, three programs

`tools/kotlin` has one code, and one program for each job, as for Rust and Dart:

| Program | What it does |
|---|---|
| `apply-kotlin-rules` | Corrects the code with the rules, until it does not change, 5 times at most. It reports no finding: the format can still correct some. |
| `check-kotlin-rules` | Reports each finding of the rules. It writes nothing. |
| `format-kotlin` | Writes the layout, in `Layout.kt`: each round edits the outer code first, until no rule changes the code. With `--check`, it only reports. |

A correction runs `apply-kotlin-rules`, then `format-kotlin`, two times: the format can move a comment past
the width of a line, and the second round cuts it. The rules are first: the format keeps the line that it
cuts, also when a rule then makes this line short.

### The layout grows rule by rule

- The layout has only the rules that the user asked for. The rule `kotlin-layout` lists them.
- What no rule names stays as the author wrote it. A code line that is too long and that no
  rule can cut is reported. A line with a text stays.
- The user reads the code of a project, and asks for a new rule when a layout is not good.

### The rules use the parser of the Kotlin compiler

- The rules read the tree of `kotlin-compiler-embeddable`.
- The fix refuses a file that does not parse.
- A small engine replaces the API of ktlint and detekt: a rule visits each node, and reports a
  finding with its fix.
- The tree changes only with a model, as in ktlint. The engine gives it.
- One setting: the width of a line, `max_line_length` in the `.editorconfig` of the project. The tool
  reads it with ec4j, as ktlint does. It has no default: it stops when the key is missing.
- The rules have no configuration: they are on. A project turns a rule off in the code, with
  `@Suppress("hardening:<rule>")` and a reason.

### Built from the sources by jbang

- jbang compiles each program from the sources at its first run after a change, about 9 s, and keeps
  the result in its cache. A run on 389 files takes 10 to 14 s.
- No jar to publish, no Gradle. The sources are in Hardening, as for `dart run`.
- The parser and JUnit come from Maven Central, at the versions of the `//DEPS` lines of
  `CommandLine.kt` and of `test.kt`.
- The tests run with `jbang test.kt`.

### What goes away

- The plugin of detekt, its Gradle build and its configuration.
- `detekt-hardening.yml` in the projects, and `detekt.yml` as the place of the exceptions.
- The layout rules of Hardening: `argument_list`, `binary_expression`, `chain_wrapping`,
  `expression_body`, `standard_argument_list_wrapping`, `when_entry`.

## Other options

- detekt with its format rules, as before: two tools in one, a file of Hardening in each
  project, and the choices of the author stay.
- ktlint with a rule set of Hardening: the same engine as the format rules of detekt, so the same
  problems, and it needs a compiled rule set too.
- ktfmt as a library, with code of Hardening before it and after it: hard to understand, and each new
  wish of the user goes against ktfmt.
- A rule that needs the types (a `when` without `else` on an enum or a sealed class): the Analysis
  API of Kotlin, later, in the same tool.

## Consequences

- `local:hardening:kotlin:check-code` runs `check-kotlin-rules` and `format-kotlin --check` on the Kotlin
  files of the project. `local:hardening:kotlin:fix-code` runs `apply-kotlin-rules`,
  then `format-kotlin`, two times.
  The project needs no Java and no jbang: the tools of the task give them.
- A Kotlin project holds no file of Hardening for Kotlin. It can remove `detekt-hardening.yml`.
- Two layouts of the same code can stay different, where no rule applies.
- The simple check of a project (decision 0007) has no tool for this layout. It is open.
- jbang has no lock file. The versions of the dependencies of the parser come from its
  POM, and osv-scanner does not see them, as it saw the `gradle.lockfile` of the plugin. jbang gets the
  Kotlin compiler of `//KOTLIN` with no checksum. It is open.
