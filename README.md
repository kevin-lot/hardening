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
the copy. The guides of the languages tell how to disable a rule:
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
