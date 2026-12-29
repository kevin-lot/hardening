# 0006. Hardening is a control tower for the projects
- Date: 2026-12-18
- Status: draft

## Context

Before this decision, each project pulled Hardening:

- The project included the task folders of Hardening with a `git::` URL of mise, one folder for
  each language. mise cloned the last commit of `main` of Hardening.
- The CI of the project built the tools of Hardening and ran `hardening:check-code`. A stricter
  rule made the CI of each project fail on the same day. The user found the failures one project
  after the other.
- A skill, and later the prompts, held the rules for Claude. A session that did not load them did
  not get the rules.
- To test a change of Hardening, each project needed the paths of the local checkout in its
  `mise.local.toml`.

The project and Hardening depended on each other: Hardening wrote in the project, and the project
read Hardening.

## Decision

Hardening drives the projects. It knows the projects, checks them, fixes them and writes its
files in them. A project never reads Hardening.

### The list of the projects

The projects are tables of `mise.local.toml`, at the root of Hardening. Git ignores this file: each
computer has its own list.

```toml
# mise.local.toml
[_.repos.my-app]
allow = ["no-else", "order", "order-rust"]
path = "~/dev/my-app"
url = "https://github.com/my-user/my-app.git"

[_.repos.my-flutter-app]
allow = ["no-else", "order", "order-dart"]
languages = ["dart"]
path = "~/dev/my-flutter-app"
url = "https://github.com/my-user/my-flutter-app.git"
```

| Key | Meaning |
|---|---|
| `agents` | `true` lets the agents of the control tower open pull requests in the project. |
| `allow` | The rules of the project. The sync and the check need this key. |
| `check` | `false` keeps the project out of `local:check-repos`. |
| `committed` | `true` when the project has the copies in its git. Without this key, the sync hides them from git. The agents need this key. |
| `languages` | The languages to check. Without this key, Hardening finds them. |
| `path` | The checkout of the project on this computer. |
| `system-packages` | The Ubuntu packages that the check of the project builds with, or `[]`. The agents need this key. |
| `url` | The repository to clone when the project has no `path`. The agents need this key. |

- mise keeps the table `_` for the data of the user, and does not read it
  ([its doc](https://mise.jdx.dev/configuration.html)). The tasks read it with yq.
- On GitHub, the variable `HARDENING_REPOS` of the repository holds the same TOML, without the
  `path`. The workflows write it in `mise.local.toml` before they run a task.
- Hardening is always a project, without a table. Its code is in `tools/`, not at the root, so
  `repos.sh` gives its languages. It has no `path`: it is the checkout that runs the task, so a
  worktree syncs itself. `local:check-repos` skips it: its tests and its tools hold, as text, the
  comments that turn a rule off. Its own `local:check` checks it.
- A task takes a project by its name, with `--repo`. The list gives its `path`, or its `url`.
- A project has only the rules of `allow`, and a new rule goes to no project before the user adds it.
  The list is long, but it tells all the rules of the project in one place.
- `committed` is off by default, for a project of a team, which must not see Hardening: a forgotten
  key hides the copies.
- `HARDENING_SKIP` still turns a rule off in a project of the user: the reason is next to it, and git
  keeps it.
- The sync hides the copies in `.git/info/exclude`, not in the global ignore file of git: that file
  would hide them also in the projects that commit them.
- When git already has copies and the project has no `committed = true`, the sync stops: git would hide
  a new rule without a word.

### The languages

Without `languages`, a file at the root of the project gives each language:

| File | Language |
|---|---|
| `Cargo.toml` | `rust` |
| `pubspec.yaml` | `dart` |
| `settings.gradle.kts`, `build.gradle.kts`, `settings.gradle`, `build.gradle` | `kotlin` |

Only the root counts: the `flutter` tool writes Gradle files in the `android/` folder of each Flutter
app. Thus they do not tell that the project has its own Kotlin code. A Flutter project that has some
gives its `languages` in the list.

### The tasks of Hardening

All the tasks of Hardening are in `mise-tasks/local/`, and their libraries in
`mise-tasks/local/lib/` (rule `project-tasks`).

| Task | What it does |
|---|---|
| `local:list-repos` | It shows each project, its folder and its languages. |
| `local:check-repos` | It runs `local:hardening:check-code` on each project, or on the projects of `--repo`. |
| `local:check-agent-work` | It runs `local:check` of a project on the commits of an agent, and keeps its errors for the correction. |
| `local:choose-agent-branch` | It chooses the branch where an agent works: the one of its open pull request, or a new one from `main`. |
| `local:fix-repos` | It runs `local:hardening:fix-code` on the projects of `--repo`, then makes a commit. |
| `local:install-system-packages` | It installs with `apt-get` the packages of the key `system-packages` of a project, before its agents. |
| `local:start-agents` | It starts the agents on GitHub, on the projects with `agents = true`, or on the projects of `--repo`. `--workflow` keeps only one agent. |
| `local:sync-repos` | It writes the copies of Hardening in each project, or in the projects of `--repo`. |
| `local:hardening:check-code`, `local:hardening:fix-code` | The check and the fix of a project: the copies, the repository, then the task of each language. |
| `local:hardening:<language>:check-code`, `local:hardening:<language>:fix-code` | The check and the fix of one language, its format too: `cargo fmt`, `dart format`, and the Kotlin tool (decision 0008). |
| `local:hardening:prompt <name>` | It runs Claude with a prompt (see "The prompts"). |
| `local:hardening:audit-github` | It reads the GitHub settings of a repository, and changes nothing. |

- `HARDENING_LANGUAGES` gives the languages to the code tasks. The tasks of the control tower set
  it.
- A task runs the task of a language from its file, with the tools of its `#MISE tools=` header
  (`mise exec`). The project needs no tool of Hardening.

### A project without a `path`

- `local:check-repos` clones the `url` in `~/.cache/hardening/repos/<name>`, or moves the clone
  to the last commit, then checks it. mise trusts the configuration of this clone for the check
  only.
- `local:fix-repos` stops, and `local:sync-repos` skips the project: the clone is not the work of
  the user.

### The fix on this computer

- `local:fix-repos` writes on the current branch of a checkout of the project. It does not make a
  worktree and does not change the branch.
- `--worktree <name>` chooses a worktree of the project: its path, its folder name or its branch.
  Without it, the task uses the `path` of the project.
- The commit holds only the files that the fix changed and that had no change before. The task
  does not push.
- A file that had a change before stays out of the commit. The task names it when the fix changed
  it.

### The copies

Two folders of Hardening hold only what the sync copies into the projects. A prompt there keeps its
`prompt.md` in Hardening: the sync copies only its `rules/`. A folder whose name ends with
`generated` has the same name in a project: the reader of the project sees that Hardening writes it.

| Source in Hardening | Copy in each project | Content |
|---|---|---|
| `prompts-export/apply-guidelines-generated/rules/<rule>.md` | `.claude/rules/apply-guidelines-generated/<rule>.md` | The rules of the languages of the project, for Claude. |
| `mise-tasks-export/generated/hardening/<task>` | `mise-tasks/generated/hardening/<task>` | `audit`, `create-tag` and `create-release`, the tasks of Hardening that the CI of the project runs. |

- `mise-tasks-export/generated/` has the tree of `mise-tasks/` of a project: the tasks in
  `hardening/`, their libraries in `lib/`. The copy of a task is one file: the content of each
  library replaces the line that sources it. `base.sh` holds only what these tasks use, so a copy
  has no code of the other tasks of Hardening.
- The copied tasks are `generated:hardening:audit`, `generated:hardening:create-tag` and
  `generated:hardening:create-release`. `local/` stays for the tasks of the project, and
  `generated/` for the copies of Hardening.
- The marker `# hardening-rule: <id>` of a task names its rule. A project gets the task only with this
  rule.
- Another set of rules to copy is another folder `prompts-export/<name>-generated/rules/`.
- Hardening gets the same copies as the other projects, at the same paths. The sync has no special
  case for it.
- Claude Code loads the rules of `.claude/rules/`. It reads the key `paths` of a rule and ignores
  the other keys: it loads a rule when it reads or writes a file of its `paths`. So each copy tells
  its level after its title.
- A copy, not a link: Claude Code loads a link to a folder outside the project only after an
  approval, and then without the rules that have `paths`.

### The sync

- A copy has a mark in its first 10 lines after the front matter: `GENERATED by the Hardening
  project. DO NOT EDIT.` It names no task, command or path of Hardening. In a rule, it is an HTML
  comment after the front matter. In a task, it is the second line.
- The sync replaces a file with this mark. A file with the same name and no mark belongs to the
  project: the sync shows the diff and asks before it replaces the file. `--force` replaces it
  without a question. Without a terminal, the sync stops.
- A copy that Hardening does not give anymore, or a rule that does not apply anymore, goes away.
- The sync writes no other file. A project does not run the sync, and it does not need the path of
  Hardening.
- `local:hardening:check-code` fails when a copy is not as the sync writes it, when a copied task
  is not executable, or when a copy that Hardening does not give anymore stays.

### Two levels of check

| Level | Where | Tools | Stops a pull request of the project |
|---|---|---|---|
| Simple | The CI of the project | The compiler, the tests, and the analysis that finds bugs: clippy, `flutter analyze`. No format. | yes |
| Strict | The control tower | The tools of Hardening, with its rules, and an agent | no: it opens a pull request |

- The project has no agent: the agents of Hardening work on it.
- The CI of the project does not need Hardening. A clone of the project alone passes its check.
- The CI of a project never runs a tool of Hardening: no `order-check`, no shellcheck, shfmt,
  actionlint or zizmor, no check of the copies.
- Only Hardening writes and checks the format. `local:check` of a project does not run `cargo fmt` or
  `dart format`, also not to check: a second place that decides the format can refuse the code of
  Hardening.
- A rule of Hardening does not stop a pull request of the project. A bad change can go into `main`:
  the next pass of the control tower fixes it.
- The strict code passes the simple check (decision 0007), so the pull request of the control tower
  passes the CI of the project.

### The control tower in the CI of Hardening

`control-tower.yml` runs `local:start-agents` on a schedule. It starts the gh aw workflows for each
project with `agents = true`. Each one takes the project as an input, so all the projects share it.

| Workflow | Days | What it does | Branch in the project |
|---|---|---|---|
| `align-design-and-doc` | The first day of the month | The agent with the prompt `align-design-and-doc`. | `hardening/align-design-and-doc` |
| `apply-guidelines` | Monday, Wednesday, Friday, Sunday, and the first day of the month | The sync, the automatic fixes, then the agent with the prompt `apply-guidelines-generated`. | `hardening/apply-guidelines` |
| `update-dependencies` | Monday, and the first day of the month | The agent with the prompt `update-dependencies`. | `hardening/update-dependencies` |

- A run costs money also when it changes nothing, because the agent reads the project. In December
  2026, `apply-guidelines` costs about $0.30 for one project, and `update-dependencies` $0.38. So
  they do not run each day. `align-design-and-doc` costs more: it reads all the docs and compares
  them with the code.
- Each run has the same ceiling: $5 for the agent and $1 for threat-detection. With the correction, the
  worst case is $12 for one agent on one project.
- A manual start of `control-tower.yml` does not start `align-design-and-doc`: `local:start-agents
  --workflow align-design-and-doc --repo <name>` starts it on one project.
- `shared/project-agent.md` holds what the workflows share: the checkouts, the network, the
  token.
- Hardening and the project are side by side, in `hardening/` and `project/`. mise reads the files
  of the parent folders: a project in the folder of Hardening would get its tools and its tasks.
- The agent does not run `mise run local:check`. A step runs it after the agent (`post-steps`), when
  the run changed the branch, and only on the commits. An agent that waits more than 5 minutes loses
  the cache of its model, and pays its whole context again: in December 2026 a run stopped at its
  ceiling for this reason. The agents that change code can compile it with a short command.
- This check has no cache of the builds. After 55 minutes it stops with no correction: the CI of the
  project gives the result.
- When this check fails, the pull request opens, and the workflow starts the agent again on it with
  the errors, one time at most. Then the job `correct` is red, and the user corrects the pull request.
- The three agents have the same model, Claude Sonnet 5.5, and the same limit of 80 turns.
  `align-design-and-doc` does one or two subjects in each run, so that it ends before this limit.
- The job of the agent runs the code of the project, and can only read. Another job opens the pull
  request, with a token of a GitHub App. The token lasts one hour at most, and works on the project
  of the run only.
- Without an open pull request, a run starts from `main` and opens one. With an open pull request, a
  run merges `main` in its branch and adds its commits: the commits of a person stay. A conflict
  with `main` stops the run, and the user solves it.
- `local:start-agents` looks for the open pull request, and gives its number to the workflow. The
  number decides if gh aw can create a pull request or push to this one: the agent has no choice.
  To create one, gh aw deletes the branch first, and GitHub closes the pull request of this branch.
- A `mise.toml` next to `project/` removes `LD_LIBRARY_PATH`. The sandbox gives it to Java, and the
  tests of an IntelliJ plugin then do not start (`Argument list too long`).
- A pull request of the GitHub App starts the CI of the project. One of `GITHUB_TOKEN` waits for an
  approval.
- The agent cannot change `.github/`: gh aw refuses the pull request. Only `align-design-and-doc` can
  change `README.md` and `CLAUDE.md`, because they are docs.

### The prompts

- A prompt is a folder. `prompts/<name>/` stays in Hardening. `prompts-export/<name>-generated/`
  also has files that the sync copies, in `rules/`.
- Its name is a verb and an object: what Claude does.

  | Folder | What Claude does |
  |---|---|
  | `prompts/align-design-and-doc` | It makes the docs short, sorted by subject, and true. |
  | `prompts/align-workflows` | It makes the GitHub Actions workflows follow the models of Hardening. |
  | `prompts/update-dependencies` | It updates the tools and the dependencies. `languages/` has one file for each language. |
  | `prompts-export/apply-guidelines-generated` | It brings the project closer to the rules. With another task, it applies the rules only to the code of this task. |

- `prompt.md` gives the goal, the result and the limits. It gives steps only where the order counts,
  as in an update: the projects are different, and Claude chooses how to work.
- `local:hardening:prompt <name>` joins the `*.md` files of the folder in one text: first the files
  of the folder, then the files of its subfolders, each level in the order of the names.
  - `--model <model>` starts an interactive session of Claude with the text. Outside a terminal, the
    task fails: Claude does not ask to trust the folder there.
  - `--save-prompt <file>` writes the text to the file, and does not run Claude.
  - One of the two is required, and they exclude each other.
  - `--repo <project>` keeps only the rules that the sync copies into the project, and Claude works in
    its checkout. Without it, the project is Hardening.
- A gh aw workflow runs the task with `--save-prompt` just before the agent, and tells the agent to
  read the file. One read gives all the rules, and a change of a rule needs no `gh aw compile`.
- The copies of the rules in a project are only for the sessions of Claude Code in this project.

### The plugin of Dart

`dart analyze` loads a plugin only from `analysis_options.yaml`, with a `path:`. The path of
Hardening is different on each computer, so the file in git cannot give it. Thus the Dart tasks
write the plugin only while they run:

1. They write the block `plugins` of Hardening between the marks `>>> hardening` and
   `<<< hardening` in `analysis_options.yaml`, with the absolute path of `tools/dart`.
2. They run the analyzer.
3. They remove the block. A `trap` on `EXIT` removes it also after an interruption.

- Before step 1, the check fails when the file has the marks: a block from an interruption must
  not go into a commit.
- `check_dart_canary` fails when the plugin does not load. Thus a missing plugin is not a silent
  pass.

## Other options

- The `git::` include of mise: the project reads Hardening, and the CI runs the last commit of
  `main`, not the reviewed copy. A stricter rule makes each CI fail on the same day.
- A git submodule: a person must run `git submodule update` after each pull, and each CI must
  fetch it.
- A gate in the CI of the project: a reusable workflow of Hardening, pinned at a commit. It stops a
  bad pull request, but the project reads Hardening again, each project must change the commit for
  each new rule, and its CI installs the tools of Hardening.
- A gate and the control tower together: the costs of the two.
- A task in the project that runs the sync, with the path of Hardening in `mise.local.toml`: the
  project then reads Hardening. Hardening is the only one to write the copies.
- A link from the project to the folder of Hardening: it works only on the computer of the user,
  not in a session of Claude in the cloud.
- Copy the libraries of the tasks in a folder of the project: more files to keep in step, for three
  tasks.
- `exported` in place of `generated`: the mark of a copy already says `GENERATED`, and the sync
  changes the files, it does not only copy them.
- An agent in each project: five copies of the same workflow to keep in step, and a secret in each
  project.
- One workflow in Hardening for each project: the same copies, in one place.
- The import of the prompt by gh aw (`imports:`, `{{#runtime-import}}`): it reads only `.github/` and
  `.agents/`, takes no folder, and refuses the `${{ }}` of the examples of the rules.
- A personal access token: it lasts for months, and the same token writes in all the projects.
- A `repo.toml` in git for the list of the projects, with a `repo.local.toml` for the paths: two files
  to read together, and Hardening is public, so it names each project.
- An environment variable for the list on a computer: its value is TOML in a TOML string.
- YAML for the list of the projects: it has traps (`no` and `on` are booleans), and the projects
  already use TOML for mise and Cargo.

## Consequences

- To add a project, add its table to `mise.local.toml` on each computer that works on it. For the
  agents, add it to the variable `HARDENING_REPOS` too, with `agents = true`, `committed = true`,
  `system-packages` and `url`, and install the GitHub App on the project. The logs of the workflows show
  this variable: do not write a private project there.
- No history shows the changes of the list, and no copy of it changes the others.
- A project of a new language needs a file in `prompts/update-dependencies/languages/`, its commands
  and its hosts in the workflows, and its build files in `protected-files`.
- A stricter rule runs on all the projects with `mise run local:check-repos`, before its merge.
- A new task to copy into the projects goes in `mise-tasks-export/generated/hardening/`, and its
  library in `mise-tasks-export/generated/lib/`.
- A new rule is a new file in `prompts-export/apply-guidelines-generated/rules/`.
- A project without the copies gets them at the next sync. It removes by hand its old `git::`
  includes and its old folders of copies.
