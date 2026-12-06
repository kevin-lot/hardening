# Hardening

Hardening gives tools that check the coding rules of
`~/Documents/dev/CLAUDE.md`. It has one tool for each language. The
strategy is in [docs/strategy.md](docs/strategy.md).

## Rules

| Rule of CLAUDE.md | Dart | Kotlin |
|---|---|---|
| Comments: 1 or 2 lines | `short_comments` | `hardening:short-comments` |
| No `else` | `no_else` | `hardening:no-else` |
| Order: named arguments | `sorted_arguments` | `hardening:sorted-arguments` |
| Order: functions, public then private | `sorted_functions` | `hardening:sorted-functions` |
| Kotlin layout | `dart format` | [Layout rules](tools/kotlin/README.md#layout-rules) |

Each rule has a fix, but the comment rule has no fix. The rules do not
check generated files.

## Use it

1. Add Hardening to the project as a git submodule:

   ```bash
   git submodule add git@github.com:kevin-lot/hardening.git tool/hardening
   ```

2. In the `mise.toml` of the project, include the tasks of Hardening. Keep
   `mise-tasks`: `includes` replaces the default folders of mise.

   ```toml
   [task_config]
   includes = ["mise-tasks", "tool/hardening/tasks"]
   ```

3. Write the managed files:

   ```bash
   mise run hardening:update
   ```

4. In the `check` task of the project, run the check of Hardening. Without
   the submodule, mise does not find the task, so test the folder first:

   ```bash
   if [[ ! -d tool/hardening/tasks ]]; then
     echo "Run: git submodule update --init" >&2
     exit 1
   fi
   mise run hardening:check
   ```

5. To use Hardening in the CI, do the steps in [docs/ci.md](docs/ci.md).

| Task | What it does |
|---|---|
| `hardening:check` | Checks the code and the managed files. It runs in the CI. |
| `hardening:fix` | Applies the automatic fixes. |
| `hardening:uninstall` | Removes the managed parts. The exceptions of the project stay. |
| `hardening:update` | Moves Hardening to its last commit, then writes the managed files. |

The managed files are the `.editorconfig` block, the `hardening` plugin of
`analysis_options.yaml`, and the first line of `CLAUDE.md`. The guides of
the languages tell how to disable a rule: [Dart](tools/dart/README.md),
[Kotlin](tools/kotlin/README.md).

## Development

1. Install the tools:

   ```bash
   mise install
   ```

2. Run all the checks:

   ```bash
   mise run check
   ```
