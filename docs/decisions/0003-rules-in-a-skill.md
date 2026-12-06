# 0003. The skill hardening carries the rules, and marks delimit each managed part

- Date: 2026-12-07
- Status: accepted
- Pull request: none

## Context

Before this decision:

- The first line of the `CLAUDE.md` of a project imported all the rules.
  Each session read them, also for a short question.
- `hardening:update` changed `analysis_options.yaml` with yq.
  yq read and wrote the full file.
  It could change the quotes, the lists and the comments of the project.
- `hardening:uninstall` removed the key `plugins.hardening`.
  It also removed what the user wrote by hand in that key.
- A rule that no tool checks had no place to go.
  An example is the form of the CI: one `ci.yml`, `concurrency`, a `ci-passed` job.

## Decision

### The skill

| Part | Place |
|---|---|
| The skill | `skills/hardening/SKILL.md` |
| The rules | `skills/hardening/rules/` |
| The link in a project | `.claude/skills/hardening`, to the skill of the submodule |
| The link in Hardening | `.claude/skills/hardening`, to `skills/hardening`, in git |

- `hardening:update` writes the link. Git ignores the link in a project.
- The skill has three steps:
  1. Before a change: read the rules.
  2. During the change: write the code with the rules.
  3. After the change: run `hardening:fix` and `hardening:check`, then read the diff again.
- The block of `CLAUDE.md` has one line: load the skill before a change.

### The marks

Each managed part is a block between `>>> hardening` and `<<< hardening`.
The comment of the format holds each mark.

| File | Comment | Place of the block |
|---|---|---|
| `.editorconfig` | `#` | Before the first section |
| `.gitignore` | `#` | At the end |
| `analysis_options.yaml` | `#` | First in `analyzer.exclude`, and first in `plugins` |
| `CLAUDE.md` | `<!-- -->` | At the top |

- Outside the blocks, the project is free.
- Awk writes the blocks. yq does not write a managed file.
- The exceptions of Dart (`rule: false`) stay in the block, with their reason.
- `update` stops on a part of the old layout. The user removes it by hand.

### The rules for the agent

- A rule with `check: []` has no tool. The agent checks it in step 3 of the skill.
- The first rule of this type is `github-actions-ci`.

## Other options

| Option | Why we did not choose it |
|---|---|
| Keep the import in `CLAUDE.md` | Each session reads all the rules. A rule for the agent makes the import longer. |
| A copy of the skill in the project | The copy can be older than the submodule. A link cannot. |
| The copy or the link in git | The submodule is in each project. A link from `update` is enough. |
| A plugin of Claude Code | Its version does not follow the commit of the submodule. |
| Keep yq for `analysis_options.yaml` | yq writes the full file. A block changes only its lines. |
| A field `Checked by` in the template | The field `check` already tells it: an empty list means the agent. |
| A link from the skill to a file outside it | In a project, the folder of the skill is the path of the link. The link does not work. |

## Consequences

- A link in the skill stays in the skill folder.
- A new managed part is a block with the two marks.
- A new rule without a tool has `check: []`.
- A project with the old layout fails at the next `update`. The user removes the old lines by hand, then runs `update` again.
- The rules are in the context only when the skill is loaded. `check` and `fix` still find the errors.
