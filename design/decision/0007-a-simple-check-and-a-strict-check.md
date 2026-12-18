# 0007. A simple check in the project, a strict check in the control tower
- Date: 2026-12-16
- Status: draft

## Context

The rules of Hardening apply at two moments:

| Moment | Who applies the rule | How |
|---|---|---|
| Live | Claude, in a session in the project | It reads the copies in `.claude/rules/apply-guidelines-generated/`. |
| CI | A tool | It checks the code after the change. |

Before decision 0006, the CI of a project ran `hardening:check-code` from a `git::` include:

- mise cloned all of Hardening, at the last commit of `main`.
- The task built the tools of Hardening in the CI of the project: `order-check` with
  `cargo run`, the Dart plugin from a path, a jar of format rules.
- A stricter rule made the CI of each project fail on the same day.

Decision 0006 removes the include. The CI of a project keeps its native checks only:

| Check | Tool | In the CI of the project |
|---|---|---|
| The lints of Hardening for clippy | `[lints.clippy]` of `Cargo.toml`, read by `cargo clippy` | yes |
| The format | `cargo fmt`, `dart format`, the format engine of Kotlin | yes |
| The order, `else`, the comments | `order-check`, the Dart plugin, the jar of format rules | no |
| The workflows and the shell scripts | actionlint, zizmor, shellcheck, shfmt | no |
| The copies and the managed blocks | `hardening:check-code` | no |

Three questions stay open:

- Which check can stop a pull request of the project before its merge?
- Do the copies that Claude reads live and the tools of the CI have the same version?
- When the control tower makes a project stricter, does the CI of the project still pass?

## Decision

### Two levels of check

| Level | Where | Tools | Configuration | Stops a pull request of the project |
|---|---|---|---|---|
| Simple | The CI of the project | The native tools: the formatter, the linter, the compiler, the tests | The files of the project | yes |
| Strict | The control tower | The tools of Hardening, with its rules injected | The files of Hardening | no: it opens a pull request |

- The CI of the project does not need Hardening. A clone of the project alone passes its check.
- The control tower checks out the project. It applies the prompt rules, with an agent and the
  prompt `apply-guidelines-generated`, and the algorithmic rules, with its tools. Then it opens a
  pull request in the project.
- On this computer, `mise run local:check-repos` and `mise run local:fix-repos` do the strict
  level. Later, the CI of Hardening does it too (roadmap).

### The invariant: strict code passes the simple check

A rule of Hardening only restricts the forms that the native tools accept. It never makes a form
that a native tool refuses.

```
Code that the simple check accepts
  ┌──────────────────────────────────────────┐
  │  Code that the strict check accepts      │
  │  ┌────────────────────────────────┐      │
  │  │ it passes the simple check too │      │
  │  └────────────────────────────────┘      │
  └──────────────────────────────────────────┘
```

- The pull request of the control tower passes the CI of the project, without a change to that
  CI.
- Before it opens the pull request, the control tower runs `mise run local:check` of the
  project. When it fails, the control tower opens no pull request.
- The tests of Hardening check the invariant: on each fixture after the fix, the native tool
  alone passes.
- Kotlin comes first: its format comes from the standard format rules of `detekt-formatting`, and
  Hardening replaces 6 of them (indent, chain wrapping, argument list, binary expression,
  expression body, `when` entry). The standard rules alone can refuse the form of Hardening.

| Language | Native tool | What Hardening changes | Invariant |
|---|---|---|---|
| Rust | rustfmt, clippy | `order-check` reports the order and `else`. It has no fix. | Only with the `allow` of clippy |
| Dart | `dart format`, `dart analyze` | The plugin sorts and removes `else`. | Yes, with no configuration |
| Kotlin | detekt, with its formatting plugin | A plugin of detekt. It replaces 6 standard format rules: indent, wrapping… | Only with the configuration of the project |

### The measure for Rust and Dart

Each language has two samples of code that passes the strict check: a project, and the tool of
Hardening for the language.

For Rust, rustfmt and clippy 1.100.1 checked a project of 23 files and `tools/rust`, 3 files.
`order-check` gives 0 on both. rustfmt gives 0 in each run. Each run gives the number of findings
of clippy.

| Configuration | Project | `tools/rust` |
|---|---|---|
| Simple: the lints of the project | 0 | 0 |
| Simple: the lints of the project, without its 9 `allow` for Hardening | 856 | 134 |
| Simple: the default lints of clippy | 636 | 96 |

- rustfmt accepts the order of Hardening, also the order of the `use` items.
- The default lints refuse the form of Hardening: `needless_return` (635 and 96) refuses the last
  `return` of the rule "no else", and `single_match` (1) asks for `if let`.
- The projects turn on all the groups of clippy. Then more lints refuse the form of Hardening:
  `needless_return` (572 and 96), `question_mark_used` (156 and 4),
  `missing_docs_in_private_items` (121 and 30), `arbitrary_source_item_ordering` (4 and 4) and
  `option_if_let_else` (3).
- So the invariant holds only with the `allow` of `Cargo.toml`, as for Kotlin with its managed
  file. `hardening:check-code` checks `manual_let_else`, `single_match`, `question_mark` and
  `question_mark_used`, but not `needless_return`.

For Dart, `dart format` and `dart analyze` of Flutter 3.50 checked a project of 312 files and
`tools/dart`, 28 files.

| Configuration | Project | `tools/dart` |
|---|---|---|
| Strict: the lints of the project and the plugin of Hardening | 0 | 0 |
| Simple: the lints of the project | 0 | 0 |
| Simple: only the recommended lints, `flutter_lints` or `lints` | 0 | 0 |

- `dart format` gives 0 on both. It does not move the declarations.
- The lint `directives_ordering` of the projects accepts the order of the imports of Hardening.
- So the invariant holds for Dart with no configuration. The lints that the projects do not turn
  on are not measured.

### Kotlin: detekt

Replaced by [0008](0008-one-kotlin-tool-on-ktfmt.md): one Kotlin tool, the rules of Hardening then ktfmt.

For Kotlin, Hardening uses detekt, with its plugin `detekt-formatting`. Each language has one tool:

- detekt sees the types, with `--classpath`. A rule of Hardening can then use the type of an
  expression. A format engine alone sees only the syntax.
- detekt reads its configuration from YAML files. The strict check adds the file of Hardening with
  `--config`, with no file in the project.
- `detekt-formatting` runs a format engine as a library, at a fixed version. Its standard format
  rules stay the same, so the format of the code stays the same.
- In detekt 2.x, `detekt-formatting` is the artifact `dev.detekt:detekt-rules-ktlint-wrapper`, and
  its rule set has the key `ktlint:`. detekt 2.0.0-alpha.8 runs the format engine 2.0.0. The rules
  of Hardening use the engine 1.8.0, so they move to 2.0.0 too.
- The detekt CLI runs without Gradle: `--plugins` loads the jar of the rules of Hardening,
  `--config` gives its configuration, `--auto-correct` fixes. An init script of Gradle, given with
  `-I`, can print the classpath of the project without a change to the project.
- Hardening gets the CLI and `detekt-formatting` from Maven Central, as dependencies of the Gradle
  build of `tools/kotlin`. Its task `installDetekt` puts the CLI and its plugins in `build/detekt`,
  and the tasks run them with `java`.
- Each Kotlin rule of Hardening moves to the format engine 2.0.0. An adapter runs it in detekt on a
  copy of the file, as the format rules of detekt do, and gives the fixed text to detekt. The rule
  `NoElse` is a rule of detekt itself. `tools/kotlin` is a plugin of detekt.
- detekt runs the rule sets in the order of `--plugins`, and the rules of a set in the order of its
  configuration. This order replaces the order "run after" of the format engine 1.8.0.
- The strict check runs detekt with `--disable-default-rulesets`: only the format rules and the
  rules of Hardening. The other rule sets of detekt are a choice of the project, in its simple
  check.

### The measure of the format rules

The format engine, at version 1.8.0 and without detekt, checked two samples of code that passes
the strict check: a project of 407 Kotlin files, and `tools/kotlin` of Hardening, 35 files. Each run
gives the number of findings.

The measure was done before the choice of detekt, with the engine alone. `detekt-formatting` runs
the same standard rules, at its own version. So the result tells what the configuration of detekt
must turn off. The [measure with detekt](#the-measure-with-detekt) follows.

| Configuration | Project | `tools/kotlin` |
|---|---|---|
| Strict: the block of `.editorconfig` and the rule set of Hardening | 0 | 0 |
| Simple, with the block of `.editorconfig` | 0 | 0 |
| Simple, without the block | 7568 | 64 |
| Simple, with the block but with the standard rules that Hardening replaces | 3920 | 62 |

- The invariant holds only when the project turns off the standard rules that Hardening replaces.
  Before detekt, the managed block of `.editorconfig` did it. With detekt, the configuration of the
  project does it.
- 8 standard rules refuse the form of Hardening: `argument-list-wrapping`,
  `blank-line-between-when-conditions`, `chain-method-continuation`, `chain-wrapping`,
  `function-expression-body`, `indent`, `multiline-expression-wrapping` and `when-entry-bracing`.
  In detekt, they are `ArgumentListWrapping`, `BlankLineBetweenWhenConditions`,
  `ChainMethodContinuation`, `ChainWrapping`, `FunctionExpressionBody`, `Indentation`,
  `MultilineExpressionWrapping` and `WhenEntryBracing`.
- So the simple check of a Kotlin project is weaker than all the standard format rules: the strict
  check gives these rules back, in the form of Hardening.
- Without the block, the code also fails for its configuration, not for a conflict: for example,
  the names of the tests in backticks.

### The measure with detekt

Replaced by [0008](0008-one-kotlin-tool-on-ktfmt.md): one Kotlin tool, the rules of Hardening then ktfmt.

detekt 2.0.0-alpha.8 checked the same two samples, in the mode `light`, without a classpath. In the
project, it checked 385 files: it stops with an exception on the 22 copied files of `upstream/`, a
bug of the alpha.

| Configuration | Project: format rules | Project: other rules | `tools/kotlin`: format rules | `tools/kotlin`: other rules |
|---|---|---|---|---|
| The default configuration of detekt | 13359 | 3666 | 453 | 304 |
| With the managed file | 326 | 1770 | 30 | 211 |
| With the managed file, but with the 9 rules that Hardening replaces | 5036 | 1770 | 93 | 211 |
| With the managed file, the exceptions of the project, `ReturnCount` and `LoopWithTooManyJumpStatements` turned off | 9 | 1376 | 30 | 179 |

The managed file of the measure gives the code style `ktlint_official`, each format rule turned on,
140 columns, the 8 rules and `StringTemplateIndent` turned off, the options of the signatures of
the code style, and `FunctionName` turned off in the tests.

- The 8 rules refuse the form of Hardening with detekt too: 4710 findings in the project, 63 in
  `tools/kotlin`. The managed file turns them off.
- detekt does not take the defaults of the code style: its default configuration gives a value to
  each option. So the managed file gives the values of the code style, for example for the
  signatures.
- With the managed file, 326 and 30 format findings stay. 317 of the 326 come from files that the
  project already excludes from the format in its `.editorconfig`: a copied parser, the test data,
  and the names of the files `*Format.kt`. With the same exceptions in detekt, 9 and 30 stay:
  - 38 `NoUnusedImports`: real unused imports. The engine 1.8.0 did not report them. Hardening
    adds no import, so they are not a conflict.
  - 1 `SpacingAroundComma` in a KDoc: a false finding of the engine 2.0.0.
- Two other rules refuse the form of Hardening: `ReturnCount` (351 and 29) and
  `LoopWithTooManyJumpStatements` (28 and 3). The rule "no else" makes early `return`, `continue`
  and `break`. The managed file turns them off.
- `MaxLineLength` at 140 columns still gives 137 findings: it does not count the lines as the
  format engine does.
- The other findings are not a conflict with Hardening: `StringShouldBeRawString` (916 and 167),
  `MagicNumber`, the rules of complexity. The project chooses them in its `detekt.yml`, or in a
  baseline.
- `style.ClassOrdering` is off in the default configuration.
- So the invariant holds with detekt when the managed file turns off the rules that Hardening
  replaces, `ReturnCount` and `LoopWithTooManyJumpStatements`, and when the project moves its
  exceptions to its `detekt.yml`. The other findings are choices of the project.
- After the measure, Hardening took the form of detekt for the elvis and the indent. Now the
  managed file turns off 5 format rules, and turns on `StringTemplateIndent` and
  `style.ClassOrdering`.

### The configuration of detekt

Replaced by [0008](0008-one-kotlin-tool-on-ktfmt.md): one Kotlin tool, the rules of Hardening then ktfmt.

The simple check runs without Hardening, so its configuration is in the project. The strict check
adds the configuration of Hardening with `--config a.yml:b.yml`: detekt merges the files.

| File | Content | Read by | Written by |
|---|---|---|---|
| `detekt-hardening.yml` of the project | The options of the code style. The format rules that Hardening replaces, `ReturnCount` and `LoopWithTooManyJumpStatements` turned off, `MaxLineLength` at 140 columns, `style.ClassOrdering` turned on | The simple check and the strict check | `hardening:fix-code`: a managed file, a copy of the file of Hardening |
| `detekt.yml` of the project | The rules of the project, and its exceptions to the rules of Hardening | The simple check and the strict check | The project |
| The configuration of the plugin of Hardening, in its jar | The rules of Hardening, turned on, in the order that they run | The strict check only, when `--plugins` loads the jar | Hardening |

- Hardening writes a full file, not a block in `detekt.yml`. A YAML file cannot have the key of a
  rule set two times, and the project can set its own format rules.
- The project gives its two files to detekt, in its Gradle configuration and in its task
  `local:check`.
- `style.ClassOrdering` gives the order of the blocks of a class, as the Kotlin Coding Conventions:
  the properties, the secondary constructors, the functions, then the companion object. The
  managed file turns it on, so the simple check of a project checks this order.
  `hardening:declaration_order` gives the same order, and adds the order in each block and its fix.
- Hardening keeps a rule of its own only where detekt has no form for it. Where detekt has one, as
  for an elvis over several lines and for the indent, the format rule of detekt applies.
- A rule file of Hardening tells only what Hardening adds to detekt.
- Without its formatting plugin, detekt has no format rule. Then no rule refuses the form of
  Hardening, but the simple check does not check the format. So the project keeps the plugin.

### The same version live and in the CI

- The copies that Claude reads live come from the last sync of the project.
- The strict check uses the tools of the same commit of Hardening as the copies. A check from the
  last commit of `main` can refuse code that follows the copies.
- A copy tells when its tool runs only from Hardening. Then a session does not look for this tool
  in the project.

### The algorithmic rules come from outside the project

Each tool of the strict level runs on the checkout of the project with the rules of Hardening. The
project declares nothing.

| Language | How Hardening injects its rules |
|---|---|
| Rust | `cargo run` of `tools/rust` on the files of the project. |
| Dart | A block in `analysis_options.yaml`, only while the task runs, and `dart run hardening:fix-code`. |
| Kotlin | `detekt --plugins` with the jar of `tools/kotlin`, and `--config` with the `detekt.yml` of Hardening. |

### To verify before this decision is accepted

1. Done for Kotlin, with the format engine alone and with detekt 2.0.0-alpha.8: see
   [The measure with detekt](#the-measure-with-detekt). With detekt, it holds with the managed file
   and the exceptions of the project. A test
   of Hardening must still check it on each fixture.
2. Done for Rust and Dart, see [The measure for Rust and Dart](#the-measure-for-rust-and-dart).
   The same test of Hardening must check it on each fixture.
3. The detekt CLI 2.x. Done: `--auto-correct` with the rules of a plugin, in the test of the rule
   set, which runs the CLI with the managed file. Still to verify:
   - the exception of detekt on the copied files of `upstream/`;
   - the mode `full`, with the classpath: more rules;
   - the lines that `MaxLineLength` counts;
   - the order of priority of the files of `--config`: the exceptions of the project must win;
   - the validation of the configuration: without the plugin of Hardening, a key `hardening:` in
     the `detekt.yml` of the project can fail the simple check. `config.excludes` can skip it.
4. The init script of Gradle on a project with more than one module.
5. What a session of Claude in the cloud has in the project: the copies, without `mise.local.toml`
   and without the tasks `hardening:*`.

## Other options

- Push only, without the invariant: the pull request of the control tower can fail in the CI of
  the project. The user fixes it by hand.
- Pull, with a checkout of `main` of Hardening in the CI of the project: the strict check stops a
  pull request before its merge. But the version is not the version of the copies, and a stricter
  rule makes each CI fail on the same day.
- Pull, with the `git::` include for `hardening:check-code` only: the same problems, and the
  project has the tasks `hardening:*` again (decision 0006).
- Pull, with the tools of Hardening at the version of the sync: Hardening publishes `order-check`
  in its releases, the project pins it in `mise.toml`, and `check-code` becomes one more copy. The
  version is right, but the project depends on Hardening again, and the Dart and Kotlin rules need
  their own path.
- The format engine alone, with the rules of Hardening, as before this decision: the invariant
  holds with the managed block of `.editorconfig`. But the engine sees only the syntax: a rule
  cannot use a type.
- detekt and the format engine as two tools: two configurations for one language.

## Consequences

The Kotlin parts are replaced by [0008](0008-one-kotlin-tool-on-ktfmt.md).

- The CI of a project runs its native checks only. `local:check` of a project does not run
  `hardening:check-code`.
- A rule of Hardening does not stop a pull request of the project. The next pass of the control
  tower finds the problem and opens a pull request.
- Each new rule of Hardening has a test of the invariant: the native tool alone passes on its
  fixtures after the fix.
- A rule that cannot keep the invariant goes to the native configuration of the project, with the
  sync, or it is not a rule of Hardening.
- A Kotlin project runs detekt and `detekt-formatting` in its simple check. It has no other format
  tool, and no managed block in `.editorconfig`.
- A Kotlin project keeps the managed file `detekt-hardening.yml`: it is the configuration of the
  simple check, as the lints of `Cargo.toml`. The strict check cannot inject it in place of the
  project.
- A Kotlin project writes its exceptions to the rules of Hardening in its `detekt.yml`. Only the
  strict check uses them.
- A Kotlin project moves its format exceptions of `.editorconfig` to its `detekt.yml`: the key
  `excludes` of a rule, or of all the rules.
- `tools/kotlin` is a plugin of detekt, the jar `hardening-detekt.jar`. The rule set of the format
  engine 1.8.0 and its CLI go away. `hardening:check-code` and `hardening:fix-code` run detekt.
- A Kotlin project turns a rule of Hardening off with `@Suppress("hardening:<rule>")`, or with
  `active: false` in its `detekt.yml`, with a reason above.
- `hardening:check-code` also asks for `needless_return = "allow"` in `Cargo.toml`: the default
  lints of clippy refuse the last `return` of the rule "no else".
