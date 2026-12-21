# 0008. One Kotlin tool: the rules of Hardening, then ktfmt
- Date: 2026-12-18
- Status: draft

## Context

Before this decision, the Kotlin rules of Hardening were a plugin of detekt, with the format rules
of detekt and a managed file `detekt-hardening.yml` in each project. This had problems:

- Two tools in one: the format rules of detekt (a format engine that corrects the code) and the
  rules of Hardening. They do not agree: the plugin replaced 6 format rules, and the managed file
  turned off 5 more and 2 other rules of detekt.
- A format engine that corrects the code keeps the choices of the author: a list on more lines, a
  trailing comma, a cut in a comment. Two layouts of the same code stay different.
- A project held a file of Hardening (`detekt-hardening.yml`), and Hardening wrote it.
- The plugin was a Gradle build: 1 min 40 s in the CI of Hardening, and a jar in `build/`.

The other languages of Hardening use the official formatter, plus the extensions of Hardening:
`dart format` and `tools/dart`, `rustfmt` and `tools/rust`. Kotlin has no official formatter.
ktfmt rebuilds the layout from the tree, as `dart format` and `rustfmt` do.

## Decision

### One tool

`tools/kotlin` is one program, `hardening-kotlin.kt`. It runs on a file in this order:

1. The rules of Hardening that change the code: `declaration_order`, `sorted_functions`,
   `sorted_arguments`, then `no_else`.
2. The passes that remove the choices of the author: the line breaks inside an expression, the
   trailing commas, the cuts in a paragraph of `//` comments.
3. ktfmt, as a library: the style of kotlinlang.org, 140 columns. Two options of the library are
   not in its CLI: ktfmt adds and removes the trailing commas (`COMPLETE`), and it cuts the
   lambdas itself (`preserveLambdaBreaks = false`).
4. A pass after ktfmt: each annotation of a declaration or of a parameter goes on its own line,
   and a parameter list with an annotation gets one parameter on each line. ktfmt joins an
   annotation to its declaration when the line fits, and it has no option for this.
5. Again from step 1, until the file does not change, 5 times at most.

Then the rules that only report run: `no_infix_declaration`, `short_comments`, and each finding
that has no fix.

### The rules use the parser of ktfmt

- The rules of Hardening read the tree of the Kotlin compiler. ktfmt embeds the same compiler, so
  the rules move with only a change of their imports.
- A small engine replaces the API of ktlint and detekt: a rule visits each node, and reports a
  finding with its fix.
- The tree changes only with a model, as in ktlint. The engine gives it.
- No configuration: the rules are on, at 140 columns. A project turns a rule off in the code, with
  `@Suppress("hardening:<rule>")` and a reason.

### Built from the sources by jbang

- jbang compiles the tool from its sources at the first run after a change, about 9 s, and keeps
  the result in its cache. A run on 389 files takes 10 to 14 s.
- No jar to publish, no Gradle. The sources are in Hardening, as for `dart run`.
- ktfmt and JUnit come from Maven Central, at the versions of the `//DEPS` lines.
- The tests run with `jbang test.kt`.

### What goes away

- The plugin of detekt, its Gradle build and its configuration.
- `detekt-hardening.yml` in the projects, and `detekt.yml` as the place of the exceptions.
- The layout rules of Hardening: `argument_list`, `binary_expression`, `chain_wrapping`,
  `expression_body`, `standard_argument_list_wrapping`, `when_entry`. ktfmt gives the layout.

### The measure on a project

The tool ran on a copy of a project of 389 Kotlin files.

- Two layouts of the same code, the original and the style of Google at 100 columns, give the
  same code after the tool. 16 files still differ: 6 by the cuts of a comment, 3 by the blank
  lines between properties, 7 by imports that the second layout had removed.
- A second run changes no file.
- The code tokens are the same before and after, in sorted order: the tool moves code, but it
  adds or removes none, except the `else`.
- 1 finding stays: `short_comments`, on a comment that ktfmt cuts on 3 lines.
- The CLI of ktfmt 0.65.1 alone, at 140 columns, still changes 89 files of the output: the
  trailing commas, the unused imports, and the version.

## Other options

- detekt with its format rules, as before: two tools in one, a file of Hardening in each
  project, and the choices of the author stay.
- ktlint with a rule set of Hardening: the same engine as the format rules of detekt, so the same
  problems, and it needs a compiled rule set too.
- The CLI of ktfmt, then the rules of Hardening: two tools. The CLI has no option for the trailing
  commas and the lambdas, and the rules change the layout after it.
- A fork of ktfmt: all of ktfmt to compile and to update. The library gives what the rules need.
- A rule that needs the types (a `when` without `else` on an enum or a sealed class): the Analysis
  API of Kotlin, later, in the same tool.

## Consequences

- `local:hardening:kotlin:check-code` and `local:hardening:kotlin:fix-code` run
  `jbang hardening-kotlin.kt check` and `fix` on the Kotlin files of the project. The project needs
  no Java and no jbang: the tools of the task give them.
- A Kotlin project holds no file of Hardening for Kotlin. It can remove `detekt-hardening.yml`.
- The layout of a Kotlin project changes once: the layout of ktfmt replaces the layout of detekt.
- The layout is not the layout of ktfmt alone: the pass after ktfmt puts the annotations on their
  own lines. An annotation of a type or of an expression stays in its line.
- A jbang script keeps its layout: ktfmt puts a space after the `//` of its directives, and jbang
  does not read them then. The rules of Hardening still apply to it.
- The rule `expression_body` is not in the tool. A new rule can give it back, as a rule that
  changes the code before ktfmt.
- The simple check of a project (decision 0007) cannot run the CLI of ktfmt with the same options.
  It is open.
- jbang has no lock file. The versions of the dependencies of ktfmt come from its POM, and
  osv-scanner does not see them, as it saw the `gradle.lockfile` of the plugin. jbang gets the
  Kotlin compiler of `//KOTLIN` with no checksum. It is open.
