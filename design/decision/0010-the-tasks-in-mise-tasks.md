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
| `tasks/lib/*.sh` | `mise-tasks/local/lib/*.sh`, as the rule `project-tasks` asks |
| The copies in `mise-tasks/local/hardening/` of Hardening | `mise-tasks/generated/hardening/`, as in each project |

The names follow: `local:hardening:check-code`, `local:hardening:dart:check-code`. A task of
`mise-tasks-export/` has the same path under `mise-tasks/` of a project:
`mise-tasks-export/generated/hardening/audit` is `generated:hardening:audit`.

### No include mode

- `languages()` reads only `HARDENING_LANGUAGES`. The tasks of the control tower set it.
- `run_language_task` runs the task from its file, with `run_task`.
- The tasks do not update a clone of mise (`update_clone`): no project includes them.

### The sync in Hardening

In Hardening, `local:sync-repos --repo hardening` writes the copies of the rules and of
`mise-tasks-export/` (decision 0006), as in the other projects, and the tool index.

## Other options

| Option | Why we did not choose it |
|---|---|
| Keep `tasks*/` for the sources | Two trees, and the names of the include that no project uses. |
| `mise-tasks/local/hardening/lib/` for the libraries | The rule `project-tasks` puts the sourced files in `mise-tasks/local/lib/`. |
| Keep the include mode until the migration of the projects | The include points to folders that do not exist anymore. A migration is needed in any case. |

## Consequences

- A new task for the projects goes in `mise-tasks-export/generated/hardening/`, and its library in
  `mise-tasks-export/generated/lib/`.
- A project that still includes `tasks/` or `tasks-<language>/` of Hardening fails after the merge.
  Its migration, by hand: remove the includes, run `mise run local:sync-repos --repo <project>`, and
  call `generated:hardening:audit`, `generated:hardening:create-tag` and
  `generated:hardening:create-release` in its CI. `hardening:prompt` has no copy yet: the roadmap
  keeps it.
- This decision replaces the folders of decision 0002 and the include of decision 0003.
