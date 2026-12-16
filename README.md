# Hardening

Hardening makes projects stricter. It gives the rules and the tools that
check them, one tool for each language.

Each file of [prompts/apply-guidelines/rules/](prompts/apply-guidelines/rules/) is one rule, with
its tools, its fix and its exceptions. The other docs are in [doc/DOC.md](doc/DOC.md).

## Use it

1. In the `mise.toml` of the project, include the tasks of Hardening and the
   folder of each language to check: `tasks-dart`, `tasks-kotlin` or
   `tasks-rust`. Keep `mise-tasks`: `includes` replaces the default folders
   of mise.

   ```toml
   [settings]
   # The git:: includes are experimental in mise.
   experimental = true

   [task_config]
   includes = [
     "mise-tasks",
     "git::https://github.com/kevin-lot/hardening.git//tasks",
     "git::https://github.com/kevin-lot/hardening.git//tasks-rust",
   ]
   ```

   The project always uses the last commit of `main`.
2. Run `mise run hardening:fix-code`. In a Kotlin project, it also writes a
   block in `.editorconfig`.
3. Put the tasks of the project in `mise-tasks/local/`. Run
   `mise run hardening:check-code` in the task `local:check`, for the CI too.

The tools do not check generated files: `GENERATED`, `DO NOT EDIT` or `DO NOT MODIFY` in a comment
of the first 10 lines, `*.g.dart`, and the Kotlin files of `build/generated/`.

`mise run hardening:audit` looks for the advisories of the dependencies. In the
CI, `hardening:create-tag` and `hardening:create-release` make a release for
each commit of `main`: see [doc/release.md](doc/release.md).

`mise tasks` lists all the tasks. To remove Hardening, remove its includes and
its block in `.editorconfig`.

## Check all the projects

`repo.toml` lists the projects, and `repo.local.toml` gives their folder on this computer. Run
`mise run local:check-repos` in Hardening to check them all. See the control tower in
[doc/DOC.md](doc/DOC.md).

## Use it with Claude

```bash
# Bring the project closer to the rules, in a pull request.
mise run hardening:prompt apply-guidelines --model opus
# Make design/ and doc/ true, with no copy, and with one index each.
mise run hardening:prompt align-design-and-doc --model opus
# Make the GitHub Actions workflows follow the models of Hardening.
mise run hardening:prompt align-workflows --model opus
```

## Disable a rule

Write the reason in a comment on the line above: without it, the check fails.

- Dart: `// ignore: hardening/<rule>`, or `// ignore_for_file: hardening/<rule>`.
- Kotlin: `@Suppress("ktlint:hardening:<rule>")`. For all the project, write
  `ktlint_hardening_<rule> = disabled` in `.editorconfig`, after the block of
  Hardening, under a new `[*.{kt,kts}]` header.
- Rust: `// order-check: keep`, only for the order. The other rules of `order-check` stay on.
- The repository (CI, shell, mise lock): the id of the rule in
  `HARDENING_SKIP`, in the `[env]` of `mise.toml`.
