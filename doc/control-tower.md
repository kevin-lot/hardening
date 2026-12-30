# Control tower

Hardening checks, fixes and updates your projects from its own folder. Decision
[0006](../design/decision/0006-a-control-tower.md) gives the reasons.

## The list of projects

Write the projects in `repo.local.toml`, at the root of Hardening. Git ignores this file: each computer
has its own list. It has two parts: `repos` for the sync, the check and the fix on this computer, and
`agents` for the agents on GitHub.

```toml
# repo.local.toml
[repos.my-app]
allow = ["no-else", "order"] # The rules of the project.
check = false                # Optional: local:check-rules-on-target skips the project.
committed = true             # Optional: the project has the copies of Hardening in its git.
languages = ["dart"]         # Optional: replaces the languages that Hardening finds.
path = "~/dev/my-app"        # The checkout of the project on this computer.

[agents.my-app]
enabled = true               # false stops the agents on the project.
languages = ["dart"]         # Optional: as in the part repos.
system-packages = []         # The Ubuntu packages of the check, or [].
url = "https://github.com/my-user/my-app.git"
```

- **`allow`:** the sync copies only these rules and their tasks, and stops without this key. A rule of another
  language does not go to the project: you can use the same list in all your projects. After you add a
  rule to Hardening, add it to each project that needs it. The rules are the files of
  `prompts-export/apply-guidelines-generated/rules/`, without `.md`.
- **`committed`:** without `true`, the sync hides the copies in `.git/info/exclude` of the checkout: the
  team of the project does not see them.

`local:check-rules-on-target` and `local:apply-rules-to-target` use only the rules of `allow` too. The
format of `dart format` has no rule: they always apply it.

To keep a rule in your own project but turn off its check, write `HARDENING_SKIP` in its `mise.toml`,
with the reason.

Hardening is a project too: its table is in `repo.toml`, in git. Add each new rule to its key `allow`.

### Send the agents to GitHub

The agents read the part `agents` in the variable `AGENT_PROJECTS` of Hardening on GitHub. After a
change of this part, send it:

```bash
mise run local:send-agent-projects-to-github
```

The task shows the text and waits for your answer. It never sends the part `repos`. The logs of the
workflows show the variable, and anyone can read them: do not write a private project in `agents`.

A project needs the copies of the rules in its git before its first agent.

Hardening finds the languages from the files at the root of the project: `Cargo.toml` for Rust,
`pubspec.yaml` for Dart, `settings.gradle.kts`, `build.gradle.kts`, `settings.gradle` or
`build.gradle` for Kotlin.

## The tasks

| Task | What it does |
| --- | --- |
| `mise run local:apply-rules-to-target --repo NAME... [--worktree WORKTREE]` | Applies the automatic fixes, then commits them. |
| `mise run local:check-rules-on-target [--repo NAME]...` | Runs `local:hardening:check-code` of Hardening on each project. It changes no file. |
| `mise run local:send-agent-projects-to-github` | Sends the part `agents` of the list to GitHub, after your answer. |
| `mise run local:start-agents [--repo NAME]... [--workflow WORKFLOW]...` | Starts the agents on GitHub, on the projects of `AGENT_PROJECTS`. |
| `mise run local:sync-repos [--repo NAME]... [--force]` | Writes the files of Hardening in the checkouts and in their worktrees. |

### Check

The check reads the files of the checkout of `path`, on its current branch.

### Fix

- The fix writes on the current branch of the checkout of `path`. `--worktree` gives another
  worktree of this checkout: its path, its folder name or its branch.
- It makes one local commit: `style: apply the automatic fixes of Hardening`. It does not push.
- A file that had a change before the fix is not in the commit. The task names it: the fix and
  the work of the user are both in it.

### Agents

Three agents work on each project with `enabled = true`. Each one opens its own pull request in the
project, or adds its commits to its open one.

- `apply-guidelines`, each Monday, Wednesday, Friday and Sunday: the sync, the automatic fixes,
  then the rules that no tool checks.
- `update-dependencies`, each Monday: the tools, the dependencies and the known vulnerabilities.
- `align-design-and-doc`: the docs become short, sorted by subject, and true. It does one or two
  subjects in each run.

The three agents also start on the first day of each month.

The sync of the agents updates the rules that the project already has in its git, and removes those that
Hardening does not have anymore. To give a new rule to the project, add it to `allow`, run the sync on
your computer, then commit the copies.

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

The sync also writes them in the other worktrees of the checkout:

- With `committed = true`, it commits them there, and nothing else: without a commit, they would stop
  the next merge or rebase. It does not push.
- It does not commit on `main`: review the files, then commit them.
- With `committed = true`, it skips a worktree on no branch, on a branch without a commit, or with a merge
  or a rebase in progress, and names it.
- It skips a folder that is not a valid worktree, and a worktree that is the `path` of another project.
- When a worktree fails, the sync does the others, then fails with the names of those that failed.

When the branch and `main` have different versions of the copies, a merge can have a conflict on them:
take one of the versions, then run the sync again.

| File | Content |
| --- | --- |
| `.claude/rules/apply-guidelines-generated/<rule>.md` | The rules of the languages of the project, for Claude. |
| `mise-tasks/generated/hardening/<task>` | `audit` with the rule `dependency-audit`, `create-tag` and `create-release` with `github-actions-ci`: copies of the tasks of Hardening for the CI. |

The sources of the tasks are in `mise-tasks-export/` of Hardening. Hardening gets the same copies.

Each copy has the mark `GENERATED by the Hardening project. DO NOT EDIT.`: after the front matter
of a rule, on the second line of a task. The sync replaces a copy with the mark. A file with the same name and without the
mark belongs to the project: the sync shows the diff and asks.
`--force` replaces it without a question, only in the checkout and not in its worktrees. Without a terminal, the sync stops.

The sync stops, and writes no copy, when git already has copies and the project has no
`committed = true`. Choose one:

- **Keep them in git:** add `committed = true` to the project.
- **Take them out of git:** run the `git rm --cached` command of the message, commit, then run the sync
  again. The files stay on your disk. This commit removes them from the disk of the other persons.

The sync also stops when a file in git, for example a workflow, calls a task that the project does not
get: its rule is not in `allow`, or the project has no `committed = true`. Add it, or remove the call.

After a change of a rule, run the sync again, or wait for the pull request of `apply-guidelines`.
