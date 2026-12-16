# 0006. Hardening is a control tower for the projects
- Date: 2026-12-15
- Status: draft

## Context

Before this decision, each project pulled Hardening (decision 0003):

- A project included the task folders of Hardening with a `git::` URL.
- A stricter rule of Hardening made the check of each project fail at the next run. The user
  found the failures one project after the other.
- The rules for Claude were only in the prompts. A session that did not start from
  `hardening:prompt` did not get them.
- To test a change of Hardening, each project needed the includes of the local checkout in its
  `mise.local.toml`.

## Decision

Hardening drives the projects. It knows the projects, checks them, fixes them and writes its
files in them.

### The list of the projects

Two TOML files at the root of Hardening give the projects:

| File | In git | Content |
|---|---|---|
| `repo.toml` | yes | Each project with its GitHub URL. |
| `repo.local.toml` | no | The keys of this computer. Each key replaces the key of `repo.toml`. |

```toml
# repo.toml
[repos.my-app]
url = "https://github.com/my-user/my-app.git"
```

```toml
# repo.local.toml
[repos.my-app]
path = "~/dev/my-app"

[repos.my-flutter-app]
path = "~/dev/my-flutter-app"
languages = ["dart"]
```

| Key | Meaning |
|---|---|
| `url` | The repository to clone when the project has no `path`. |
| `path` | The checkout of the project on this computer. |
| `languages` | The languages to check. Without this key, Hardening finds them. |

- `repo.toml` is configuration, not a doc: it names the projects. They are public.
- The tasks read the two files with yq, which reads TOML.

### The languages

Without `languages`, a file at the root of the project gives each language:

| File | Language |
|---|---|
| `Cargo.toml` | `rust` |
| `pubspec.yaml` | `dart` |
| `settings.gradle.kts`, `build.gradle.kts`, `settings.gradle`, `build.gradle` | `kotlin` |

Only the root counts: the `android/` folder of a Flutter app holds Gradle files, and they are not
Kotlin to check (decision 0002).

### The tasks of the control tower

They are tasks of Hardening, so they are in `mise-tasks/local/` (rule `project-tasks`).

| Task | What it does |
|---|---|
| `local:list-repos` | It shows each project, its folder and its languages. |
| `local:check-repos` | It runs `hardening:check-code` on each project, or on the projects of `--repo`. |
| `local:fix-repos` | It runs `hardening:fix-code` on the projects of `--repo`, then makes a commit. |
| `local:sync-repos` | It writes the files of Hardening in each project, or in the projects of `--repo`. |

- The tasks run the tasks of `tasks/` and `tasks-<language>/` from their files, with the tools of
  their `#MISE tools=` headers (`mise exec`). The project needs no include.
- `HARDENING_LANGUAGES` gives the languages to these tasks. When it is not set, `languages()`
  reads the includes, as before.

### A project without a `path`

- `local:check-repos` clones the `url` in `~/.cache/hardening/repos/<name>`, or moves the clone
  to the last commit, then checks it. mise trusts the configuration of this clone for the check
  only.
- `local:fix-repos` stops, and `local:sync-repos` skips the project: the clone is not the work of
  the user. A fix in
  the CI comes later.

### The fix

- `local:fix-repos` writes on the current branch of a checkout of the project. It does not make a
  worktree and does not change the branch.
- `--worktree <name>` chooses a worktree of the project: its path, its folder name or its branch.
  Without it, the task uses the `path` of the project.
- The commit holds only the files that the fix changed and that had no change before. The task
  does not push.
- A file that had a change before stays out of the commit. The task names it when the fix changed
  it.

### The rules and their copies

The source of the rules is `prompts/apply-guidelines/rules/`. Their copies are in
`.claude/rules/hardening/` of each project, the folder of the rules of Claude Code.

- Hardening is a project of `repo.toml` too. `local:sync-repos` writes its copies of the rules and of
  the tasks, as in the other projects. Its `languages` are in `repo.toml`: its code is in `tools/`,
  not at the root.
- The `local:check` of Hardening checks its copies: a change of a rule without a new sync fails.
- `check = false` keeps Hardening out of `local:check-repos`: its tests and its tools hold, as
  text, the comments that turn a rule off. Its own `local:check` checks it.
- The prompt `apply-guidelines` holds the rules: it works on a checkout without copies, for example
  in the CI of Hardening.
- Claude Code reads the key `paths` of a rule and ignores the other keys. It loads a rule when it
  reads or writes a file of its `paths`. A file without `paths` loads at the start of a session.
- `hardening.md` is the guide of the rules and of their levels. It has no `paths`.
- The sub-folder `hardening/` tells who owns the files. The rules of a project go next to it.
- A copy, not a link: Claude Code loads a link to a folder outside the project only after an
  approval, and then without the rules that have `paths`.

### The files that `local:sync-repos` writes

| File | Content | In git |
|---|---|---|
| `.claude/rules/hardening/<rule>.md` | A copy of each rule for the languages of the project, with `paths` for Claude. | yes |
| `.claude/rules/hardening/hardening.md` | A copy of the guide of the rules. | yes |
| `mise-tasks/local/hardening/<task>` | A copy, as one file, of the tasks of Hardening that the CI runs: `audit`, `create-tag` and `create-release`. | yes |
| `mise-tasks/local/hardening/update` | The task `local:hardening:update`: it runs `local:sync-repos` of `HARDENING_DIR` on this checkout. | yes |
| `.gitignore` | A block between `>>> hardening` and `<<< hardening` with `mise.local.toml`. | yes |
| `mise.local.toml` | `HARDENING_DIR` in `[env]`: the folder of Hardening on this computer. | no |

- A copy has a mark in its first 10 lines after the front matter: `GENERATED by hardening`. In a
  rule it is an HTML comment after the front matter, because Claude Code reads the front matter
  first. In a task it is the second line. The task replaces a copy with this mark.
- A file with the same name and no mark belongs to the project. The task shows the diff and asks
  before it replaces the file. `--force` replaces it without a question. Without a terminal, the
  task stops.
- A copy that Hardening does not give anymore, or a rule that does not apply anymore, goes away.
- A copied task is one file: the content of each library replaces the line that sources it. The
  project needs no folder of libraries.
- The block uses the marks of the other managed blocks (decision 0001).
- `mise set --file mise.local.toml` writes `HARDENING_DIR`: mise keeps the other keys and the
  format of the file.
- The copied tasks are in `mise-tasks/local/hardening/`. Their names start with `local:`, as the
  rule `project-tasks` asks, and `hardening` tells where they come from.

### The checks of the written files

`hardening:check-code` fails, in a project that has the files of `local:sync-repos`, when:

- a copy or the block is not as `local:sync-repos` writes it, or a copied task is not executable;
- a copy that Hardening does not give anymore stays;
- git does not ignore `mise.local.toml`;
- a file in git holds the path of Hardening on this computer.

## Other options

- A link from the project to the folder of Hardening: it works only on the computer of the user,
  not in a session of Claude in the cloud.
- The size of the diff to decide when to ask before a replacement: a limit of size is arbitrary.
  The mark tells who wrote the file.
- A new worktree for each fix: the user wants the fix in the work in progress.
- YAML for the list of the projects: it has traps (`no` and `on` are booleans), and the projects
  already use TOML for mise and Cargo.
- One list of the projects only in `repo.local.toml`: the list in git gives each computer the
  URLs.
- Keep the `git::` include for the tasks that the CI runs: the project then has the tasks
  `hardening:*` again, and the CI runs the last commit of Hardening, not the reviewed copy.
- Copy the libraries of the tasks in a folder of the project: more files to keep in step, for three
  tasks. One file for each task is enough.

## Consequences

- To add a project, add its URL to `repo.toml`, and its `path` to `repo.local.toml`.
- A stricter rule runs on all the projects with `mise run local:check-repos`, before its merge.
- The projects have no `git::` include of Hardening. Their CI runs the copies of the tasks of
  Hardening: `local:hardening:audit`, `local:hardening:create-tag` and
  `local:hardening:create-release`. Hardening checks their rules from its own folder.
- Each project has the rules in `.claude/rules/hardening/`, Hardening too: a global `CLAUDE.md`
  does not need to point to them.
- `local:hardening:update` needs `HARDENING_DIR`: in the CI, the task stops with a message.
- `hardening:prompt` works on Hardening only. The prompts reach a project later, from the CI of
  Hardening (roadmap).
- A new file to write in the projects goes in `tasks/lib/sync.sh`, with its check.
