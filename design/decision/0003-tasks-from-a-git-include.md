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
  `tools/` and `skills/` there.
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
- A new task, `hardening:install`, writes the files of the computer that git
  ignores, from the clone of mise:
  - the skill, in `.claude/skills/hardening`;
  - for Dart, `.hardening/analysis_options.yaml`, with the absolute path of
    the plugin in the clone.
- `hardening:update` and `hardening:check` run `hardening:install` first. A
  gh aw workflow runs it in a step before the agent.

### The workflows

| Who | Steps |
|---|---|
| A person, first time | `git clone`, `mise install`, `mise run check` |
| A person, update of Hardening | `mise run hardening:update`, then a commit of `mise.toml` and of the managed files |
| A person, after a pull | `mise run check`: mise clones the new commit when the `ref` changed |
| The CI | checkout without submodules, `mise install`, `mise run check` |
| A gh aw workflow | a step `mise run hardening:install`, then the agent |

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
- A plugin of Claude Code for the skill: its version does not follow the
  commit of Hardening.

## Consequences

- A project has no submodule `tools/hardening`, and its CI checkout needs
  no submodules.
- The commit of Hardening is in `mise.toml` only. A change of this commit is
  a change of `mise.toml`.
- The project depends on an experimental feature of mise. A new version of
  mise can change it: test the include before an upgrade of mise.
- mise makes one clone for each repository and commit. The includes of the
  languages use the same clone. We tested it with mise 2026.12.6.
- The migration of each project is a list of steps for the user, not code.
