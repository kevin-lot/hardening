# 0003. The tasks of Hardening from a git include of mise
- Date: 2026-12-11
- Status: draft

## Context

Before this decision:

- Each project had Hardening as a git submodule in `tools/hardening`, and
  included its task folders in `[task_config] includes` of `mise.toml`.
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

A project includes each task folder of Hardening with a `git::` URL. The
`ref` of the URL is the commit of Hardening that the project uses:

```toml
[settings]
# The git:: includes of [task_config] are experimental in mise.
experimental = true

[task_config]
includes = [
  "git::https://github.com/kevin-lot/hardening.git//tasks?ref=<commit>",
  "git::https://github.com/kevin-lot/hardening.git//tasks-dart?ref=<commit>",
]
```

- mise clones all of Hardening at this commit in its cache
  (`~/.cache/mise/remote-git-tasks-cache/`). The tasks find `tasks/lib`,
  `tools/` and `prompts/` there.
- Hardening is public: the clone needs no token.
- `mise lock` locks the tools in the `#MISE tools=` headers of the included
  tasks. Thus `MISE_LOCKED` stays as before.
- We tested the include, `mise lock` and `hardening:check` with
  mise 2026.12.6.

### The tasks

- `languages()` reads the languages from the `git::` includes.
- `hardening:update` writes the last commit of `main` (`git ls-remote`) in
  the `ref` of each include, then writes the managed files. It does not move
  a submodule.
- `hardening:check` fails when the includes do not all have the same `ref`.
- A new task, `hardening:install`, writes for Dart
  `.hardening/analysis_options.yaml`, with the absolute path of the plugin in
  the clone of mise. Git ignores `.hardening/`.
- `hardening:update` and `hardening:check` run `hardening:install` first.

### The workflows

| Who | Steps |
|---|---|
| A person, first time | `git clone`, `mise install`, `mise run check` |
| A person, update of Hardening | `mise run hardening:update`, then a commit of `mise.toml` and of the managed files |
| A person, after a pull | `mise run check`: mise clones the new commit when the `ref` changed |
| The CI | checkout without submodules, `mise install`, `mise run check` |
| A person, a change with Claude | `mise run prompt apply-guidelines` |
| A gh aw workflow | a step `mise run prompt <name> --output /tmp/gh-aw/agent/<name>.md`, then the agent reads this file |

### The plugin of Dart

`analysis_options.yaml` gives the plugin with a `path:`. The clone of mise
has an absolute path, different on each computer, so the file in git cannot
give it. Thus:

- `hardening:install` writes `.hardening/analysis_options.yaml`, with the
  block `plugins` of Hardening and the absolute path of `tools/dart` in the
  clone. Git ignores `.hardening/`.
- The managed block of `analysis_options.yaml` adds this file to its
  `include` list. The list keeps the other includes of the project, for
  example `package:flutter_lints/flutter.yaml`.
- Before the first `hardening:install`, the file is missing. The analyzer
  then gives the warning `include_file_not_found`: the editor and
  `dart analyze` show it.

We tested it with Dart 3.14.2: the plugin in an included file, in a list of
two includes, gives `no_else`.

### The prompts

The skill `/hardening` stops. Its files become a prompt folder.

- A prompt is a folder `prompts/<name>/`. Its name is a verb and an object:
  what Claude does. For example:

  | Folder | What Claude does |
  |---|---|
  | `apply-guidelines` | It changes the code, with the rules. It is the old `skills/hardening`. |
  | `check-guidelines` | It reads the code, and tells each finding. It changes nothing. |
  | `update-dependencies` | It updates the packages of the project. |

- One task, `prompt`, takes the name of the folder:
  - `mise run prompt <name>`: an interactive session of Claude;
  - `mise run prompt <name> "<request>"`: Claude does the request, and stops
    (`--print`);
  - `mise run prompt <name> --output <file>`: the task writes the prompt to
    the file, and does not run Claude.
- The task joins all the `*.md` files of the folder, in the order of their
  path, and gives the text to Claude with `--append-system-prompt`. It also
  gives the model.
- The task finds `prompts/` from its own path, thus in the clone of mise.
  Claude reads no file to get the rules, so it needs no access to the clone.
- A name with no folder fails, and the task gives the names of the prompts.

We tested a first version with mise 2026.12.6: the argument, `--output`,
`--print` and the interactive session. In `--print`, Claude gave the titles of
the rules, and found an `else` with the rule `no-else`, with no file read.

## Other options

- A link `.hardening` to the clone of mise: the same result, but a link does
  not work the same on each system.
- Publish the plugin of Dart on pub.dev: each change of the plugin needs a
  new version.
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
- The commit of Hardening is in `mise.toml` only. A change of this commit is
  a change of `mise.toml`.
- The project depends on an experimental feature of mise. A new version of
  mise can change it: test the include before an upgrade of mise.
- mise makes one clone for each repository and commit. The includes of the
  languages use the same clone. We tested it with mise 2026.12.6.
- The block of `CLAUDE.md` and the copy in `.claude/skills/` stop. A session
  of Claude that does not start from `mise run prompt` does not get the
  rules.
- A new prompt is a new folder in `prompts/`. The task does not change.
- The migration of each project is a list of steps for the user, not code.
