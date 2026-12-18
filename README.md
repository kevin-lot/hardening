# Hardening

Hardening makes projects stricter. It gives the rules and the tools that
check them, one tool for each language.

Each file of [prompts/apply-guidelines/rules/](prompts/apply-guidelines/rules/) is one rule, with
its tools, its fix and its exceptions. The other docs are in [doc/DOC.md](doc/DOC.md).

## Use it

Hardening works on the projects from its own folder: the projects do not include it.

1. Add the project to `repo.toml`, and its folder on this computer to `repo.local.toml`.
2. Run `mise run local:sync-repos --repo <project>`. It writes the rules in
   `.claude/rules/hardening/` and the tasks `local:hardening:*` in the project. Commit them.
3. Run `mise run local:fix-repos --repo <project>`, then `mise run local:check-repos`.

The tools do not check generated files: `GENERATED`, `DO NOT EDIT` or `DO NOT MODIFY` in a comment
of the first 10 lines, `*.g.dart`, and the Kotlin files of `build/generated/`.

`mise run local:hardening:audit` looks for the advisories of the dependencies of the project. In
the CI, `local:hardening:create-tag` and `local:hardening:create-release` make a release for each
commit of `main`: see [doc/release.md](doc/release.md).

To remove Hardening from a project, remove the files of the sync and its block in `.gitignore`.
The control tower is in [doc/DOC.md](doc/DOC.md).

## Use it with Claude

`hardening:prompt` works on the checkout where it runs: for now, on Hardening only. A project does
not include Hardening anymore, so the prompts reach it later, from the CI of Hardening.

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
- Kotlin: `@Suppress("hardening:<rule>")`, or `@file:Suppress("hardening:<rule>")` for a file.
  For copied code and test data: their paths in `HARDENING_KOTLIN_EXCLUDE`, in the `[env]` of
  `mise.toml`, as `"*/upstream/* */testData/*"`.
- Rust: `// order-check: keep`, only for the order. The other rules of `order-check` stay on.
- The repository (CI, shell, mise lock): the id of the rule in
  `HARDENING_SKIP`, in the `[env]` of `mise.toml`.
