# Hardening

Hardening makes projects stricter. It gives the rules and the tools that
check them, one tool for each language.

Each file of [the folder of the rules](prompts-export/apply-guidelines-generated/rules/) is one
rule, with its reason, its fix and its exceptions. The sync copies the rules into each project: they
tell there how to turn a rule off. The other docs are in [doc/DOC.md](doc/DOC.md).

## Use it

Hardening works on the projects from its own folder: the projects do not include it.

1. Add the project and its folder to `repo.local.toml`: see [the list of projects](doc/control-tower.md#the-list-of-projects).
2. Run `mise run local:sync-repos --repo <project>`. It writes the rules in
   `.claude/rules/apply-guidelines-generated/` and the tasks `generated:hardening:*` in the project.
   Git does not see them. To commit them, add `committed = true` to the project first.
3. Run `mise run local:apply-rules-to-target --repo <project>`, then
   `mise run local:check-rules-on-target`.

The tools do not check generated files: `GENERATED`, `DO NOT EDIT` or `DO NOT MODIFY` in a comment
of the first 10 lines, `*.g.dart`, and the Kotlin files of `build/generated/`.

`mise run generated:hardening:audit` looks for the advisories of the dependencies of the project. In
the CI, `generated:hardening:create-tag` and `generated:hardening:create-release` make a release for
each commit of `main`: see [doc/release.md](doc/release.md).

To remove Hardening from a project, remove the files of the sync.
The control tower is in [doc/DOC.md](doc/DOC.md).

## Use it with Claude

The agents of the control tower use these prompts on the projects. On a computer,
`local:hardening:prompt` works on Hardening, or with `--repo <project>` on the checkout of this
project, with only its rules.

```bash
# Bring the project closer to the rules, in a pull request.
mise run local:hardening:prompt apply-guidelines-generated --model opus --repo my-app
# Make the docs short, sorted by subject, and true.
mise run local:hardening:prompt align-design-and-doc --model opus --repo my-app
# Make the GitHub Actions workflows follow the models of Hardening.
mise run local:hardening:prompt align-workflows --model opus --repo my-app
```
