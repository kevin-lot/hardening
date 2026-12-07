# Hardening

Hardening makes projects stricter. It gives the rules, in
[skills/hardening/rules/](skills/hardening/rules/index.md), and the tools that check them, one tool for each
language. The design is in [docs/architecture.md](docs/architecture.md),
and what comes next in [docs/roadmap.md](docs/roadmap.md).

## Rules

| Rule | Dart | Kotlin |
|---|---|---|
| [GitHub Actions CI](skills/hardening/rules/github-actions-ci.md) | The skill `/hardening` | The skill `/hardening` |
| [GitHub Actions security](skills/hardening/rules/github-actions-security.md) | zizmor | zizmor |
| [GitHub settings](skills/hardening/rules/github-settings.md) | `hardening:audit` | `hardening:audit` |
| [Gradle checksum](skills/hardening/rules/gradle-checksum.md) | | `hardening:check` |
| [Kotlin layout](skills/hardening/rules/kotlin-layout.md) | `dart format` | [Layout rules](tools/kotlin/README.md#layout-rules) |
| [mise lock](skills/hardening/rules/mise-lock.md) | `hardening:check` | `hardening:check` |
| [No else](skills/hardening/rules/no-else.md) | `no_else` | `hardening:no-else` |
| [No infix](skills/hardening/rules/no-infix.md) | | `hardening:no-infix-declaration` |
| [Order](skills/hardening/rules/order.md): named arguments | `sorted_arguments` | `hardening:sorted-arguments` |
| [Order](skills/hardening/rules/order.md): kinds of declarations | `declaration_order` | `hardening:declaration-order` |
| [Order](skills/hardening/rules/order.md): functions, in groups | `sorted_functions` | `hardening:sorted-functions` |
| [Order](skills/hardening/rules/order.md): named parameters | `sorted_parameters` | |
| [Short comments](skills/hardening/rules/short-comments.md) | `short_comments` | `hardening:short-comments` |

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

5. In the CI, get the commit of the submodule. Hardening is private: a
   read-only deploy key of Hardening is a secret of the project.

   ```yaml
   - uses: actions/checkout@<sha> # v7
     with:
       persist-credentials: false
   - name: Find the commit of Hardening
     id: hardening
     run: echo "sha=$(git rev-parse HEAD:tools/hardening)" >> "${GITHUB_OUTPUT}"
   - uses: actions/checkout@<sha> # v7
     with:
       path: tools/hardening
       persist-credentials: false
       ref: ${{ steps.hardening.outputs.sha }}
       repository: kevin-lot/hardening
       ssh-key: ${{ secrets.<deploy key secret> }}
   ```

| Task | What it does |
|---|---|
| `hardening:audit` | Reads the GitHub settings of the repository. It runs only on a computer. |
| `hardening:check` | Checks the code and the managed files. It runs in the CI. |
| `hardening:fix` | Applies the automatic fixes. With files (`mise run hardening:fix -- <file>`), only to these files. |
| `hardening:uninstall` | Removes the managed parts. The exceptions of the project stay. |
| `hardening:update` | Moves Hardening to its last commit, then writes the managed files. |

A project does not pin ktlint itself: `mise run hardening:fix -- <file>`
formats a file with the ktlint of Hardening.

The managed parts are blocks between the marks `>>> hardening` and
`<<< hardening`, in `.editorconfig`, `.gitignore`, `analysis_options.yaml`
and `CLAUDE.md`. Outside the blocks, the project is free. `update` also
copies the skill `/hardening` to `.claude/skills/hardening`, and git ignores
the copy. [docs/architecture.md](docs/architecture.md#managed-files) gives
the details. The guides of the languages tell how to disable a rule:
[Dart](tools/dart/README.md), [Kotlin](tools/kotlin/README.md).

## Development

1. Install the tools:

   ```bash
   mise install
   ```

2. Run all the checks:

   ```bash
   mise run check
   ```
