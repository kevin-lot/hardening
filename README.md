# Hardening

Hardening makes projects stricter. It gives the rules and the tools that
check them, one tool for each language.

The rules are in [skills/hardening/rules/](skills/hardening/rules/), one file
for each rule. Each rule file gives the tools that check it (`check`), its fix and
its exceptions. The rules do not check generated files.

The docs are listed in [doc/DOC.md](doc/DOC.md).

## Use it

1. Add Hardening to the project as a git submodule:

   ```bash
   git submodule add https://github.com/kevin-lot/hardening.git tools/hardening
   ```

2. In the `mise.toml` of the project, include the tasks of Hardening, and
   the folder of each language that Hardening must check: `tasks-dart`,
   `tasks-kotlin` or `tasks-rust`. Keep `mise-tasks`: `includes` replaces the
   default folders of mise.

   ```toml
   [task_config]
   includes = ["mise-tasks", "tools/hardening/tasks", "tools/hardening/tasks-rust"]
   ```

   The includes give the languages, not the files: a Flutter app includes
   only `tasks-dart`, and its Android Kotlin stays out. mise installs the
   tools of a language, such as Java for Kotlin, only when the project
   includes it.

3. Write the managed files:

   ```bash
   mise run hardening:update
   ```

4. In the `check` task of the project, run the check of Hardening. Without
   the submodule, mise does not find the task, so test the folder first:

   ```bash
   if [[ ! -d tools/hardening/tasks ]]; then
     echo "Run: git submodule update --init" >&2
     exit 1
   fi
   mise run hardening:check
   ```

5. In the CI, get the submodule with the checkout. Hardening is public: no
   key is necessary.

   ```yaml
   - uses: actions/checkout@<sha> # v7
     with:
       persist-credentials: false
       submodules: true
   ```

| Task | What it does |
|---|---|
| `hardening:audit` | Reads the GitHub settings of the repository. It runs only on a computer. |
| `hardening:check` | Checks the managed files and the repository, then runs `hardening:<language>:check` for each included language. It runs in the CI. |
| `hardening:fix` | Applies the automatic fixes, with `hardening:<language>:fix` for each included language. With files (`mise run hardening:fix -- <file>`), only to these files. |
| `hardening:<language>:check` | Checks one language: `dart`, `kotlin` or `rust`. |
| `hardening:<language>:fix` | Fixes one language: `dart` or `kotlin`. Rust has no automatic fix. |
| `hardening:uninstall` | Removes the managed parts. The exceptions of the project stay. |
| `hardening:update` | Moves Hardening to its last commit, then writes the managed files. |

The managed parts are blocks between the marks `>>> hardening` and
`<<< hardening`, in `.editorconfig`, `.gitignore`, `analysis_options.yaml`,
`CLAUDE.md` and `mise.toml`. Outside the blocks, the project is free. The
block of `mise.toml` keeps the commit of Hardening in `vars.hardening_ref`:
`hardening:check` fails when it is not the commit of `tools/hardening`. `update` also
copies the skill `/hardening` to `.claude/skills/hardening`, and git ignores
the copy.

## Tools

| Language | Tool | What it does |
|---|---|---|
| Dart | An analyzer plugin, in `tools/dart/` | The editor, `dart analyze` and `flutter analyze` show its warnings. `dart fix` does not apply the fixes of a plugin: `mise run hardening:fix` does. After `hardening:update`, restart the analysis server. |
| Kotlin | A rule set for ktlint, in `tools/kotlin/` | ktlint formats the code and runs the rules. `hardening:update` writes the Kotlin part of `.editorconfig`: it disables each standard rule that a rule of Hardening replaces. A project does not pin ktlint itself. |
| Rust | `order-check`, a program on `syn`, in `tools/rust/` | It reports the code out of order and each `let … else`. It does not change the code. To run it alone: `cargo run --locked --quiet -- [FILE…]` in `tools/rust/`. |

The tools do not check generated files: a file with `GENERATED`,
`DO NOT EDIT` or `DO NOT MODIFY` in a comment of its first 10 lines, a Dart
file that ends with `.g.dart`, and a Kotlin file in `build/generated/`.

## Disable a rule

Write the reason in a comment on the line above. `mise run hardening:check`
fails when the reason is missing.

| Where | Dart | Kotlin |
|---|---|---|
| All the project | `analysis_options.yaml`: `no_else: false` under `plugins.hardening.diagnostics`. `hardening:update` keeps it. | `.editorconfig`, after the managed block, under a new `[*.{kt,kts}]` header: `ktlint_hardening_<rule> = disabled`. If the rule replaces a standard rule, enable the standard rule. |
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
