# Hardening

Hardening makes projects stricter. It gives the rules and the tools that
check them, one tool for each language.

The rules are in [prompts/apply-guidelines/rules/](prompts/apply-guidelines/rules/), one file
for each rule. Each rule file gives the tools that check it (`check`), its fix and
its exceptions. The rules do not check generated files.

The docs are listed in [doc/DOC.md](doc/DOC.md).

## Use it

1. In the `mise.toml` of the project, include the tasks of Hardening, and
   the folder of each language that Hardening must check: `tasks-dart`,
   `tasks-kotlin` or `tasks-rust`. Keep `mise-tasks`: `includes` replaces the
   default folders of mise. The `git::` includes are experimental in mise.

   ```toml
   [settings]
   experimental = true

   [task_config]
   includes = [
     "mise-tasks",
     "git::https://github.com/kevin-lot/hardening.git//tasks",
     "git::https://github.com/kevin-lot/hardening.git//tasks-rust",
   ]
   ```

   mise clones Hardening in its cache. The tasks use the last commit of
   `main`: each task updates the clone first. The includes give the
   languages, not the files: a Flutter app includes only `tasks-dart`, and
   its Android Kotlin stays out.

2. Write the managed files:

   ```bash
   mise run hardening:fix-code
   ```

3. In the `check` task of the project, run `mise run hardening:check-code`.
   The CI runs it too. Its checkout needs nothing more: Hardening is public.

4. To change the code with Claude and the rules of Hardening:

   ```bash
   mise run hardening:prompt apply-guidelines --model opus
   ```

5. To make the GitHub Actions workflows follow the models of
   [prompts/align-workflows/](prompts/align-workflows/):

   ```bash
   mise run hardening:prompt align-workflows --model opus
   ```

   Claude works in a worktree, shows the differences, then opens a pull request. To change a
   workflow in all the projects, change its model, then run the prompt in each project.

To test a local Hardening in a project, write its includes in
`mise.local.toml`. They replace the includes of `mise.toml`. Do not commit the
file:

```toml
[task_config]
includes = ["mise-tasks", "/path/to/hardening/tasks", "/path/to/hardening/tasks-rust"]
```

| Task | What it does |
|---|---|
| `hardening:audit-github` | Reads the GitHub settings of the repository. It runs only on a computer. |
| `hardening:check-code` | Checks the managed files and the repository, then runs `hardening:<language>:check-code` for each included language. It runs in the CI. |
| `hardening:fix-code` | Writes the managed files, then applies the automatic fixes, with `hardening:<language>:fix-code` for each included language. With files (`mise run hardening:fix-code -- <file>`), only to these files. |
| `hardening:<language>:check-code` | Checks one language: `dart`, `kotlin` or `rust`. |
| `hardening:<language>:fix-code` | Fixes one language: `dart` or `kotlin`. Rust has no automatic fix. |
| `hardening:prompt <name> --model <model>` | Runs Claude with the files of `prompts/<name>/` as its first message, in an interactive session. With a request after the name, Claude does it and stops. With `--save-prompt <file>`, it writes the prompt to the file: no model is necessary. |

In a Kotlin project, Hardening manages one block of `.editorconfig`, between
the marks `>>> hardening` and `<<< hardening`. Outside the block, the project
is free.

To remove Hardening, remove this block and the includes of Hardening.

## Tools

| Language | Tool | What it does |
|---|---|---|
| Dart | An analyzer plugin, in `tools/dart/` | `hardening:dart:check-code` adds the plugin to `analysis_options.yaml` while `dart analyze` or `flutter analyze` runs, then removes it. Thus the editor does not show its warnings. `dart fix` does not apply the fixes of a plugin: `mise run hardening:fix-code` does. |
| Kotlin | A rule set for ktlint, in `tools/kotlin/` | ktlint formats the code and runs the rules. `hardening:fix-code` writes the Kotlin part of `.editorconfig`: it disables each standard rule that a rule of Hardening replaces. A project does not pin ktlint itself. |
| Rust | `order-check`, a program on `syn`, in `tools/rust/` | It reports the code out of order and each `let … else`. It does not change the code. To run it alone: `cargo run --locked --quiet -- [FILE…]` in `tools/rust/`. |

The tools do not check generated files: a file with `GENERATED`,
`DO NOT EDIT` or `DO NOT MODIFY` in a comment of its first 10 lines, a Dart
file that ends with `.g.dart`, and a Kotlin file in `build/generated/`.

## Disable a rule

Write the reason in a comment on the line above. `mise run hardening:check-code`
fails when the reason is missing.

| Where | Dart | Kotlin |
|---|---|---|
| All the project | Not possible | `.editorconfig`, after the managed block, under a new `[*.{kt,kts}]` header: `ktlint_hardening_<rule> = disabled`. If the rule replaces a standard rule, enable the standard rule. |
| One file | `// ignore_for_file: hardening/<rule>` | |
| One part of the code | `// ignore: hardening/<rule>` | `@Suppress("ktlint:hardening:<rule>")` |

In Rust, write `// order-check: keep` above the type, the `match` or the
struct literal. A rule of the repository (CI, shell, mise lock) goes off
with its id in `HARDENING_SKIP`, in the `[env]` of `mise.toml`.

## Development

1. Install the tools:

   ```bash
   mise install
   ```

2. Run all the checks:

   ```bash
   mise run check
   ```
