# 0003. The tasks of Hardening from a git include of mise
- Date: 2026-12-11
- Status: draft

## Context

A project uses the tasks and the rules of Hardening in four places: the
computer of a person, the CI, a gh aw workflow and a session of Claude.

- Each place needs the last Hardening. A person must not have to think of an
  update.
- A missing Hardening must not pass without a word. When a folder of
  `includes` is missing, mise and the Dart analyzer show no error. We tested
  it with mise 2026.12.6 and Dart 3.14.2.
- Claude needs the rules, also in the CI and in gh aw, where the sandbox
  stops the access to other folders.

## Decision

### The include

A project includes each task folder of Hardening with a `git::` URL, with
no `ref`: the project always uses the last commit of `main`.

```toml
[settings]
# The git:: includes of [task_config] are experimental in mise.
experimental = true

[task_config]
includes = [
  "git::https://github.com/kevin-lot/hardening.git//tasks",
  "git::https://github.com/kevin-lot/hardening.git//tasks-dart",
]
```

- mise clones all of Hardening, branch `main`, in its cache
  (`~/.cache/mise/remote-git-tasks-cache/`). The tasks find `tasks/lib`,
  `tools/` and `prompts/` there.
- mise does not update this clone: after the first clone, it keeps the same
  commit. Thus each task of Hardening updates the clone first:
  1. `git fetch` in the clone, then a compare with `origin/main`.
  2. When the clone is behind, `git pull --ff-only`, then the task runs again
     with the new code.

  mise has no setting to update a remote include, so the tasks do it.
- Hardening is public: the clone needs no token.
- `mise lock` locks the tools in the `#MISE tools=` headers of the included
  tasks, for `MISE_LOCKED`.
- We tested the include, `mise lock` and `hardening:check-code` with
  mise 2026.12.6. We also tested that mise does not update the clone.

### A local Hardening for a test

To test a change of Hardening in a project, the project gives the path of the
local checkout in `mise.local.toml`:

```toml
[task_config]
includes = ["/path/to/hardening/tasks", "/path/to/hardening/tasks-dart"]
```

- The `includes` of `mise.local.toml` replace the `includes` of `mise.toml`.
  mise does not join them. We tested it with mise 2026.12.6.
- To go back to the `git::` includes, remove the file.
- Hardening does not write `.gitignore`: the developer chooses the includes,
  and how git ignores `mise.local.toml`.

### The tasks

Hardening keeps few tasks:

| Task | What it does |
|---|---|
| `hardening:check-code` | It checks the managed blocks, the reasons of the exceptions and the rules of the repository, then runs the check of each included language. |
| `hardening:fix-code` | It writes the managed blocks, then runs the fix of each included language. |
| `hardening:<language>:check-code`, `hardening:<language>:fix-code` | The check and the fix of one language, in the folder of the language (decision 0002). |
| `hardening:prompt <name>` | It runs Claude with a prompt folder (see "The prompts"). |
| `hardening:audit` | It looks for the advisories of the dependencies in the lock files (osv-scanner). |
| `hardening:create-tag`, `hardening:create-release` | They make the release of a commit of `main`, only in the CI (decision 0004). |
| `hardening:audit-github` | It reads the GitHub settings of the repository, and changes nothing. It runs only on a computer: the token of the CI cannot read these settings. |

- `languages()` reads the languages from the includes: a `git::` URL or a
  local path.
- No task installs, updates or removes Hardening:
  - No file of the computer is necessary: the tasks find all in the clone of
    mise.
  - A managed block that is not up to date is a finding of
    `hardening:check-code`, and `hardening:fix-code` writes it again.
  - A removal of Hardening is a list of steps in the docs.
- The name of a task is a verb and an object, for example `audit-github`:
  a verb alone does not tell what the task does.

### The workflows

| Who | Steps |
|---|---|
| A person, first time | `git clone`, `mise install`, `mise run local:check` |
| A person, new commit of Hardening | nothing: the next task updates the clone. When a managed block changed, `mise run hardening:fix-code`, then a commit |
| A person, a test of a local Hardening | the includes of the local checkout in `mise.local.toml` |
| A person, a change with Claude | `mise run hardening:prompt apply-guidelines --model <model>` |
| The CI | checkout, `mise install`, `mise run local:check` |
| A gh aw workflow | a step `mise run hardening:prompt <name> --save-prompt /tmp/gh-aw/agent/<name>.md`, then the agent reads this file |

### The plugin of Dart

`analysis_options.yaml` gives the plugin with a `path:`. The clone of mise
has an absolute path, different on each computer, so the file in git cannot
give it. `dart analyze` has no option for another options file. Thus the Dart
tasks write the plugin only while they run:

1. They write the block `plugins` of Hardening between the marks
   `>>> hardening` and `<<< hardening` in `analysis_options.yaml`, with the
   absolute path of `tools/dart` in the clone.
2. They run the analyzer. The fixes do not need the block: their tool has the
   rules.
3. They remove the block. A `trap` on `EXIT` removes it also after an
   interruption.

- Before step 1, `hardening:check-code` fails when the file has the marks: a block
  from an interruption must not go into a commit.
- `check_dart_canary` fails when the plugin does not load. Thus a missing
  plugin is not a silent pass.
- The editor does not get the plugin. Claude gets the rules in its prompt.
- A project cannot turn off a Dart rule for all its code: no project did it.
  It writes `// ignore` or `// ignore_for_file` in the code.

### The prompts

- A prompt is a folder `prompts/<name>/`. Its name is a verb and an object:
  what Claude does:

  | Folder | What Claude does |
  |---|---|
  | `align-design-and-doc` | It makes `design/` and `doc/` true, with no copy and with one index of links each, in a worktree, then opens a pull request. |
  | `align-workflows` | It makes the GitHub Actions workflows follow the models of Hardening, in a worktree, then opens a pull request. |
  | `apply-guidelines` | It brings the whole project closer to the rules, then opens a pull request. With another task, it applies the rules only to the code of this task. |

- `prompt.md` gives the goal, the result and the limits. It does not give a
  list of steps or commands: the projects are different, and Claude looks at
  the project, then chooses how to work. The user reviews the pull request.
- One task, `hardening:prompt`, takes the name of the folder:
  - `mise run hardening:prompt <name> --model <model>`: an interactive session
    of Claude, that starts with the prompt;
  - `mise run hardening:prompt <name> --save-prompt <file>`: the task writes the
    prompt to the file, and does not run Claude.
- The task joins all the `*.md` files of the folder: first the files of the
  folder, then the files of its subfolders, each level in the order of the
  names. Thus `prompt.md` comes before `rules/` and `models/`.
- The text is the first message to Claude, so Claude starts at once.
- The session is always interactive: outside a terminal, the task fails. There,
  Claude does not ask to trust the folder, and the user cannot answer.
- `--model` and `--save-prompt` exclude each other, and one of them is
  required. Without `--model`, Claude takes the model of the settings of each
  person, and the result changes from one to the other. With `--save-prompt`,
  Claude does not run: in a gh aw workflow, the workflow gives the model.
- The task finds `prompts/` from its own path, thus in the clone of mise.
  Claude reads no file to get the rules, so it needs no access to the clone.
- A name with no folder fails, and the task gives the names of the prompts.

## Other options

- A file that git ignores, `.hardening/analysis_options.yaml`, with the path
  of the plugin, in the `include` list of `analysis_options.yaml`: a task must
  write it before the first analysis. It works (tested with Dart 3.14.2), but
  it needs a task `hardening:install`.
- A link `.hardening` to the clone of mise: the same result, but a link does
  not work the same on each system.
- Publish the plugin of Dart on pub.dev: each change of the plugin needs a
  new version.
- A `ref` with a commit in each include: each new commit of Hardening needs a
  change in each project, and a project can stay on an old commit.
- A git submodule: a person must run `git submodule update` after each
  pull, and the CI and the gh aw workflow must fetch it.
- A task of the project that clones Hardening at a commit kept in `[vars]`
  of `mise.toml`: mise loads the tasks when it starts, so the tasks of
  Hardening come only at the next command. The `git::` include does the same
  work with no code.
- A skill, with a copy to `.claude/skills/` in the CI and in gh aw:
  each place needs a copy step, and a person must load the skill.
- A plugin of Claude Code, from the clone with `--plugin-dir`: the version
  follows the commit, but a session that does not start from mise has no
  plugin, and gh aw starts its own Claude.
- Tell Claude to read the files of the rules: Claude needs access to the
  clone, out of the project.
- The prompt in the system prompt of Claude (`--append-system-prompt`): it
  stays complete in a long session, but Claude waits for a message of the
  user before it starts.

## Consequences

- Each project uses the last commit of `main` of Hardening, also in the CI.
  A bad commit of Hardening makes the check of each project fail: test a
  change of Hardening on a project with `mise.local.toml` before the merge.
- The project depends on an experimental feature of mise. A new version of
  mise can change it: test the include before an upgrade of mise.
- mise makes one clone for each repository and `ref`. The includes of the
  languages use the same clone. We tested it with mise 2026.12.6.
- A session of Claude that does not start from `mise run hardening:prompt`
  does not get the rules.
- In a long session, Claude can summarize the prompt and lose a part of the
  rules. Start a new session for each task.
- A new prompt is a new folder in `prompts/`. The task does not change.
