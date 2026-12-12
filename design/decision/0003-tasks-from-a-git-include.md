# 0003. The tasks of Hardening from a git include of mise
- Date: 2026-12-11
- Status: draft

## Context

No project has Hardening as a submodule now. This section tells what was true
before this decision, until 2026-12-12:

- Four projects (lite-lsp, lokal-drive, podkast and zed-lite-lsp) had
  Hardening as a git submodule in `tools/hardening`, and included its task
  folders in `[task_config] includes` of `mise.toml`. gitree never had the
  submodule: it started with the `git::` include.
- After a `git pull`, a person had to run `git submodule update` too. If not,
  the old Hardening stayed, and nothing told the person.
- The CI needed `submodules: true` in its checkout.
- In a gh aw workflow, the agent fetched the submodule after its merge of
  `main`, and the firewall had to let it.
- If the folder was missing, mise and the Dart analyzer did not show an
  error. The check passed with no rule. We tested it with mise 2026.12.6 and
  Dart 3.14.2.
- `hardening:update` copied the skill `/hardening` to `.claude/skills/`, and
  the block of `CLAUDE.md` told Claude to load it. The skill was missing in
  the CI and in gh aw, because git ignores the copy.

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
  tasks. Thus `MISE_LOCKED` stays as before.
- We tested the include, `mise lock` and `hardening:check` with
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
  and how git ignores `mise.local.toml`. No task reports an old block of
  `.gitignore`: remove it by hand.

### The tasks

Hardening keeps few tasks:

| Task | What it does |
|---|---|
| `hardening:check-code` | It checks the managed blocks, the reasons of the exceptions and the rules of the repository, then runs the check of each included language. |
| `hardening:fix-code` | It writes the managed blocks, then runs the fix of each included language. |
| `hardening:<language>:check-code`, `hardening:<language>:fix-code` | The check and the fix of one language, in the folder of the language (decision 0002). |
| `hardening:prompt <name>` | It runs Claude with a prompt folder (see "The prompts"). |
| `hardening:audit-github` | It reads the GitHub settings of the repository, and changes nothing. It runs only on a computer: the token of the CI cannot read these settings. It was `hardening:audit`. |

- `languages()` reads the languages from the includes: a `git::` URL or a
  local path.
- The tasks `hardening:install`, `hardening:update` and `hardening:uninstall`
  stop:
  - No file of the computer is necessary: the tasks find all in the clone of
    mise.
  - An old managed block is a finding of `hardening:check-code`, and
    `hardening:fix-code` writes it again.
  - A removal of Hardening is a list of steps in the docs.
- The name of a task is a verb and an object, for example `audit-github`:
  a verb alone does not tell what the task does. Thus `hardening:check` and
  `hardening:fix` become `hardening:check-code` and `hardening:fix-code`, and
  the same for the tasks of each language.

### The workflows

| Who | Steps |
|---|---|
| A person, first time | `git clone`, `mise install`, `mise run check` |
| A person, new commit of Hardening | nothing: the next task updates the clone. When a managed block changed, `mise run hardening:fix-code`, then a commit |
| A person, a test of a local Hardening | the includes of the local checkout in `mise.local.toml` |
| A person, a change with Claude | `mise run hardening:prompt apply-guidelines --model <model>` |
| The CI | checkout without submodules, `mise install`, `mise run check` |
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

The skill `/hardening` stops. Its files become a prompt folder.

- A prompt is a folder `prompts/<name>/`. Its name is a verb and an object:
  what Claude does:

  | Folder | What Claude does |
  |---|---|
  | `align-workflows` | It makes the GitHub Actions workflows follow the models of Hardening, in a worktree, then opens a pull request. |
  | `apply-guidelines` | It changes the code, with the rules. It is the old `skills/hardening`. |

- One task, `hardening:prompt`, takes the name of the folder:
  - `mise run hardening:prompt <name> --model <model>`: an interactive session
    of Claude;
  - `mise run hardening:prompt <name> --model <model> "<request>"`: Claude does
    the request, and stops (`--print`);
  - `mise run hardening:prompt <name> --save-prompt <file>`: the task writes the
    prompt to the file, and does not run Claude. The name `--output` looked
    like the answer of Claude.
- The task joins all the `*.md` files of the folder: first the files of the
  folder, then the files of its subfolders, each level in the order of the
  names. Thus `steps.md` comes before `rules/` and `models/`.
- The text is the first message to Claude, so Claude starts at once. It is not
  in the system prompt (`--append-system-prompt`): there, Claude waits for a
  message of the user.
- `--model` is required to run Claude: without it, Claude takes the model of
  the settings of each person, and the result changes from one to the other.
- The task finds `prompts/` from its own path, thus in the clone of mise.
  Claude reads no file to get the rules, so it needs no access to the clone.
- A name with no folder fails, and the task gives the names of the prompts.

We tested a first version with mise 2026.12.6: the argument, the
option that writes the file, `--print` and the interactive session. In `--print`, Claude gave the titles of
the rules, and found an `else` with the rule `no-else`, with no file read.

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
- Keep the submodule: a person must run `git submodule update` after each
  pull, and the CI and the gh aw workflow must fetch it.
- A task of the project that clones Hardening at a commit kept in `[vars]`
  of `mise.toml`: mise loads the tasks when it starts, so the tasks of
  Hardening come only at the next command. The `git::` include does the same
  work with no code.
- Keep the skill, and copy it to `.claude/skills/` in the CI and in gh aw:
  each place needs a copy step, and a person must load the skill.
- A plugin of Claude Code, from the clone with `--plugin-dir`: the version
  follows the commit, but a session that does not start from mise has no
  plugin, and gh aw starts its own Claude.
- Tell Claude to read the files of the rules: Claude needs access to the
  clone, out of the project.

## Consequences

- A project has no submodule `tools/hardening`, and its CI checkout needs
  no submodules.
- Each project uses the last commit of `main` of Hardening, also in the CI.
  A bad commit of Hardening makes the check of each project fail: test a
  change of Hardening on a project with `mise.local.toml` before the merge.
- The project depends on an experimental feature of mise. A new version of
  mise can change it: test the include before an upgrade of mise.
- mise makes one clone for each repository and `ref`. The includes of the
  languages use the same clone. We tested it with mise 2026.12.6.
- The block of `CLAUDE.md` and the copy in `.claude/skills/` stop. A session
  of Claude that does not start from `mise run hardening:prompt` does not get the
  rules.
- A new prompt is a new folder in `prompts/`. The task does not change.
- The migration of each project is a list of steps for the user, not code.
