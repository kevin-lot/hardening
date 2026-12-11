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
- A new task, `hardening:skill`, copies the skill to
  `.claude/skills/hardening`. `hardening:update` runs it. A gh aw workflow
  runs it in a step before the agent.

### The workflows

| Who | Steps |
|---|---|
| A person, first time | `git clone`, `mise install`, `mise run check` |
| A person, update of Hardening | `mise run hardening:update`, then a commit of `mise.toml` and of the managed files |
| A person, after a pull | `mise run check`: mise clones the new commit when the `ref` changed |
| The CI | checkout without submodules, `mise install`, `mise run check` |
| A gh aw workflow | a step `mise run hardening:skill`, then the agent |

### Open point: the plugin of Dart

`analysis_options.yaml` gives the plugin with a `path:`. The cache of mise
is an absolute path, different on each computer. Thus the file in git cannot
give it. The options:

- A task of Hardening writes a link `.hardening` to the cache, and git
  ignores it. `analysis_options.yaml` gives `.hardening/tools/dart`. The
  editor finds the plugin only after the first run of a task of Hardening.
- Publish the plugin on pub.dev, at the version of the commit.

This decision stays a draft until this point has an answer.

## Other options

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
