# Hardening

Hardening makes projects stricter. It gives the rules, in
[rules/](rules/index.md), and the tools that check them, one tool for each
language. The strategy is in [docs/strategy.md](docs/strategy.md).

## Rules

| Rule | Dart | Kotlin |
|---|---|---|
| [GitHub Actions security](rules/github-actions-security.md) | zizmor | zizmor |
| [GitHub settings](rules/github-settings.md) | `hardening:audit` | `hardening:audit` |
| [Gradle checksum](rules/gradle-checksum.md) | | `hardening:check` |
| [Kotlin layout](rules/kotlin-layout.md) | `dart format` | [Layout rules](tools/kotlin/README.md#layout-rules) |
| [mise lock](rules/mise-lock.md) | `hardening:check` | `hardening:check` |
| [No else](rules/no-else.md) | `no_else` | `hardening:no-else` |
| [No infix](rules/no-infix.md) | | `hardening:no-infix-declaration` |
| [Order](rules/order.md): named arguments | `sorted_arguments` | `hardening:sorted-arguments` |
| [Order](rules/order.md): kinds of declarations | `declaration_order` | `hardening:declaration-order` |
| [Order](rules/order.md): functions, in groups | `sorted_functions` | `hardening:sorted-functions` |
| [Order](rules/order.md): named parameters | `sorted_parameters` | |
| [Short comments](rules/short-comments.md) | `short_comments` | `hardening:short-comments` |

Each rule has a fix, but the comment rule has no fix. The rules do not
check generated files.

## Use it

1. Add Hardening to the project as a git submodule:

   ```bash
   git submodule add git@github.com:kevin-lot/hardening.git tools/hardening
   ```

2. In the `mise.toml` of the project, include the tasks of Hardening. Keep
   `mise-tasks`: `includes` replaces the default folders of mise.

   ```toml
   [task_config]
   includes = ["mise-tasks", "tools/hardening/tasks"]
   ```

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

5. To use Hardening in the CI, do the steps in [docs/ci.md](docs/ci.md).

| Task | What it does |
|---|---|
| `hardening:audit` | Reads the GitHub settings of the repository. It runs only on a computer. |
| `hardening:check` | Checks the code and the managed files. It runs in the CI. |
| `hardening:fix` | Applies the automatic fixes. With files (`mise run hardening:fix -- <file>`), only to these files. |
| `hardening:uninstall` | Removes the managed parts. The exceptions of the project stay. |
| `hardening:update` | Moves Hardening to its last commit, then writes the managed files. |

A project does not pin ktlint itself: `mise run hardening:fix -- <file>`
formats a file with the ktlint of Hardening.

The managed files are the `.editorconfig` block, the `hardening` plugin of
`analysis_options.yaml`, and the first line of `CLAUDE.md`. The block of
`.editorconfig` comes before the sections of the project: the last section
wins, so the exceptions of the project come after it. The guides of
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
