# Control tower

Hardening checks, fixes and updates your projects from its own folder. Decision
[0006](../design/decision/0006-a-control-tower.md) gives the reasons.

## The list of projects

Write the projects in `mise.local.toml`, at the root of Hardening. Git ignores this file.

```toml
# mise.local.toml
[_.repos.my-app]
agents = true              # Optional: the agents work on the project. It needs committed, system-packages and url.
allow = ["no-else", "order"] # The rules of the project.
check = false              # Optional: local:check-repos skips the project.
committed = true           # Optional: the project has the copies of Hardening in its git.
languages = ["dart"]       # Optional: replaces the languages that Hardening finds.
path = "~/dev/my-app"      # The checkout of the project on this computer.
system-packages = []       # With agents: the Ubuntu packages of the check, or [].
url = "https://github.com/my-user/my-app.git"
```

- **`allow`:** the sync copies only these rules and their tasks, and stops without this key. A rule of another
  language does not go to the project: you can use the same list in all your projects. After you add a
  rule to Hardening, add it to each project that needs it. The rules are the files of
  `prompts-export/apply-guidelines-generated/rules/`, without `.md`.
- **`committed`:** without `true`, the sync hides the copies in `.git/info/exclude` of the checkout: the
  team of the project does not see them.

`local:check-repos` and `local:fix-repos` use only the rules of `allow` too. The format of
`dart format` has no rule: they always apply it.

To keep a rule in your own project but turn off its check, write `HARDENING_SKIP` in its `mise.toml`,
with the reason.

For the agents, write the tables of the projects with `agents = true`, without `path`, in the variable
`HARDENING_REPOS` of the repository on GitHub: "Settings", "Secrets and variables", "Actions", "Variables". Without it, the
workflow `control-tower.yml` fails. The logs of the workflows show this variable, and anyone can read
them: do not write a private project there.

Do not add Hardening: it is always a project. The sync writes its copies of the rules and of the
tasks, as in the other projects, in the checkout that runs the task. Its own `local:check` checks it.

Hardening finds the languages from the files at the root of the project: `Cargo.toml` for Rust,
`pubspec.yaml` for Dart, `settings.gradle.kts`, `build.gradle.kts`, `settings.gradle` or
`build.gradle` for Kotlin.

## The tasks

| Task | What it does |
| --- | --- |
| `mise run local:list-repos` | Shows each project, its folder and its languages. |
| `mise run local:check-repos [--repo NAME]...` | Runs `local:hardening:check-code` of Hardening on each project. It changes no file. |
| `mise run local:fix-repos --repo NAME... [--worktree WORKTREE]` | Applies the automatic fixes, then commits them. |
| `mise run local:start-agents [--repo NAME]... [--workflow WORKFLOW]...` | Starts the agents on GitHub. |
| `mise run local:sync-repos [--repo NAME]... [--force]` | Writes the files of Hardening in the checkouts. |

### Check

A project without `path` is checked in a clone of `~/.cache/hardening/repos/<name>`, at the last
commit of its default branch. The task trusts the `mise.toml` of this clone for the check only.

### Fix

- The fix writes on the current branch of the checkout of `path`. `--worktree` gives another
  worktree of this checkout: its path, its folder name or its branch.
- It makes one local commit: `style: apply the automatic fixes of Hardening`. It does not push.
- A file that had a change before the fix is not in the commit. The task names it: the fix and
  the work of the user are both in it.
- A project without `path` cannot be fixed.

### Agents

Three agents work on each project with `agents = true`. Each one opens its own pull request in the
project, or adds its commits to its open one.

- `apply-guidelines`, each Monday, Wednesday, Friday and Sunday: the sync, the automatic fixes,
  then the rules that no tool checks.
- `update-dependencies`, each Monday: the tools, the dependencies and the known vulnerabilities.
- `align-design-and-doc`: the docs become short, sorted by subject, and true. It does one or two
  subjects in each run.

The three agents also start on the first day of each month.

After an agent, the workflow runs `mise run local:check` on its work. When it fails, the workflow
starts the agent again on the pull request with the errors, one time at most. If it still fails, the
run is red: correct the pull request by hand.

You can add commits to these pull requests: the next run keeps them, and merges `main`. When there is
a conflict with `main`, the run fails: solve it, or close the pull request.

After a change in the first part (the front matter) of a workflow of `.github/workflows/*.md`, run
`gh aw compile`.

### Sync

The sync writes these files in the checkout, and no other file. With `committed = true`, review them,
then commit them. Without it, the sync also writes the lines that hide them in `.git/info/exclude`.
Hardening writes them again: a project does not run the sync.

| File | Content |
| --- | --- |
| `.claude/rules/apply-guidelines-generated/<rule>.md` | The rules of the languages of the project, for Claude. |
| `mise-tasks/generated/hardening/<task>` | `audit` with the rule `dependency-audit`, `create-tag` and `create-release` with `github-actions-ci`: copies of the tasks of Hardening for the CI. |

The sources of the tasks are in `mise-tasks-export/` of Hardening. Hardening gets the same copies.

Each copy has the mark `GENERATED by the Hardening project. DO NOT EDIT.`: after the front matter
of a rule, on the second line of a task. The sync replaces a copy with the mark. A file with the same name and without the
mark belongs to the project: the sync shows the diff and asks.
`--force` replaces it without a question. Without a terminal, the sync stops.

The sync stops, and writes no copy, when git already has copies and the project has no
`committed = true`. Choose one:

- **Keep them in git:** add `committed = true` to the project.
- **Take them out of git:** run the `git rm --cached` command of the message, commit, then run the sync
  again. The files stay on your disk. This commit removes them from the disk of the other persons.

The sync also stops when a file in git, for example a workflow, calls a task that the project does not
get: its rule is not in `allow`, or the project has no `committed = true`. Add it, or remove the call.

After the first sync, `local:hardening:check-code` fails when:

- a copy is not as the sync writes it, or a copy that Hardening does not give anymore stays.

`mise run local:sync-repos --repo <project>` in Hardening corrects it.
