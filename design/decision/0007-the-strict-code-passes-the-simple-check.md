# 0007. The strict code passes the simple check
- Date: 2026-12-18
- Status: draft

## Context

The control tower checks the projects with the tools of Hardening, and opens a pull request in
each project (decision 0006). The CI of the project runs only its native tools: the compiler, the
tests, and the analysis that finds bugs. It does not check the format.

A pull request of the control tower must pass the CI of the project. When a rule of Hardening makes
a form that a native tool refuses, the pull request fails, and the user fixes it by hand.

## Decision

### The invariant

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

- After each agent, the control tower runs `mise run local:check` of the project. When it fails, the
  pull request opens, and the agent corrects it, one time at most (decision 0006).
- The tests of Hardening check the invariant: on each fixture after the fix, the native tool
  alone passes.

| Language | Native tool | What Hardening changes | Invariant |
|---|---|---|---|
| Rust | clippy | `cargo fmt` gives the format. `apply-rust-rules` sorts and removes the simple `else`, and `check-rust-rules` reports the others. | Only with the `allow` of clippy |
| Dart | `dart analyze` | `apply_dart_rules` sorts and removes `else`, then `dart format` gives the format. | Yes, with no configuration |
| Kotlin | the native check of the project | `format-kotlin` gives the layout of Hardening (decision 0008). | Open |

### The measure for Rust

rustfmt and clippy 1.100.1 checked a project of 23 files and `tools/rust`, 3 files. `check-rust-rules`
gives 0 on both. rustfmt gives 0 in each run. Each run gives the number of findings of clippy.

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
- So the invariant holds only with the `allow` of `Cargo.toml`. `local:hardening:check-code`
  checks `manual_let_else`, `single_match`, `question_mark`, `question_mark_used` and
  `needless_return`.

### The measure for Dart

`dart format` and `dart analyze` of Flutter 3.50 checked a project of 312 files and `tools/dart`,
28 files.

| Configuration | Project | `tools/dart` |
|---|---|---|
| Strict: the lints of the project and the plugin of Hardening | 0 | 0 |
| Simple: the lints of the project | 0 | 0 |
| Simple: only the recommended lints, `flutter_lints` or `lints` | 0 | 0 |

- `dart format` gives 0 on both. It does not move the declarations.
- The lint `directives_ordering` of the projects accepts the order of the imports of Hardening.
- So the invariant holds for Dart with no configuration. The lints that the projects do not turn
  on are not measured.

### The same version live and in the control tower

- The copies that Claude reads live come from the last sync of the project.
- The control tower syncs the project before its check: its tools and the copies come from the
  same commit of Hardening.

### The tools of Hardening come from outside the project

Each tool of the strict level runs on the checkout of the project with the rules of Hardening. The
project declares nothing.

| Language | How Hardening runs its rules |
|---|---|
| Rust | `cargo run` of `tools/rust` on the files of the project. |
| Dart | A block in `analysis_options.yaml`, only while the task runs (decision 0006), and `tools/dart/bin/apply_dart_rules.dart` for the corrections. |
| Kotlin | `jbang` of the programs of `tools/kotlin` on the files of the project (decision 0008). |

## Other options

- No invariant: the pull request of the control tower can fail in the CI of the project. The user
  fixes it by hand.
- The tools of Hardening in the CI of the project: decision 0006 refuses a gate.

## Consequences

- Each new rule of Hardening has a test of the invariant: the native tool alone passes on its
  fixtures after the fix.
- A rule that cannot keep the invariant goes to the native configuration of the project, with the
  sync, or it is not a rule of Hardening.
- clippy and `dart analyze` stay in the CI of a project: they find bugs. So each one is a constraint
  on the rules of Hardening.
- The format is not a constraint: only Hardening writes and checks it (decision 0006).
