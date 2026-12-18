# 0010. The tasks in mise-tasks
- Date: 2026-12-18
- Status: draft

## Context

Hardening had two trees of tasks:

- `tasks/`, `tasks-dart/`, `tasks-kotlin/` and `tasks-rust/`: the tasks for the projects, with the
  names `hardening:<task>` and `hardening:<language>:<task>`. The layout came from the `git::`
  include of decisions 0002 and 0003: a project included one folder for each of its languages.
- `mise-tasks/local/`: the tasks of Hardening itself, and the copies of `audit`, `create-tag` and
  `create-release` that the sync writes in each project (decision 0006).

Since decision 0006, a project does not include Hardening. The layout of the include had no use,
and the same task was in two places in Hardening: its source and its copy.

## Decision

### One tree

| Before | After |
|---|---|
| `tasks/hardening/<task>` | `mise-tasks/local/hardening/<task>` |
| `tasks-<language>/hardening/<language>/<task>` | `mise-tasks/local/hardening/<language>/<task>` |
| `tasks/lib/*.sh` | `mise-tasks/lib/*.sh`, as the rule `project-tasks` asks |
| The copies in `mise-tasks/local/hardening/` of Hardening | None: the sources are there |

The names follow: `local:hardening:check-code`, `local:hardening:dart:check-code`. A task copied into
a project has the same path and the same name there.

### No include mode

- `languages()` reads only `HARDENING_LANGUAGES`. The tasks of the control tower set it.
- `run_language_task` runs the task from its file, with `run_task`.
- The tasks do not update a clone of mise (`update_clone`): no project includes them.

### The sync in Hardening

In Hardening, `local:sync-repos --repo hardening` writes the copies of the rules and the tool index. It does not
write copies of the tasks: the sources are in the same folder. The check of the copies does the same.

## Other options

| Option | Why we did not choose it |
|---|---|
| Keep `tasks*/` for the sources | Two trees, and the names of the include that no project uses. |
| `mise-tasks/local/hardening/lib/` for the libraries | The rule `project-tasks` puts the sourced files in `mise-tasks/lib/`. |
| Keep the include mode until the migration of the projects | The include points to folders that do not exist anymore. A migration is needed in any case. |

## Consequences

- A new task for the projects goes in `mise-tasks/local/hardening/`, and its library in
  `mise-tasks/lib/`.
- A project that still includes `tasks/` or `tasks-<language>/` of Hardening fails after the merge.
  Its migration, by hand: remove the includes, run `mise run local:sync-repos --repo <project>`, and
  call `local:hardening:audit`, `local:hardening:create-tag` and `local:hardening:create-release` in
  its CI. `hardening:prompt` has no copy yet: the roadmap keeps it.
- This decision replaces the folders of decision 0002 and the include of decision 0003.
