# Architecture

Hardening makes other projects stricter, for the style and for the
security. It holds the rules, the tools that check them, and the mise tasks
that apply them in each project.

## Tools find, agents fix

- A tool check gives the same result each time. It costs nothing to run,
  it is fast, and it can block the CI.
- An agent alone guarantees nothing. Its result changes from one run to the
  next. Each run costs tokens. A fixed error can come back in the next commit.
- So a rule is a ratchet: it keeps what an agent fixed.
- A rule with `check: []` has no tool. The skill `/hardening` tells the
  agent to check it.

## Layout

```
skills/hardening/   The skill that the projects load.
  SKILL.md          The steps: read the rules, write the code, check it.
  rules/            One rule in each file, from TEMPLATE.md. index.md imports them.
    order/          The full specification of the order, for each language.
tasks/
  hardening/        The mise tasks that the projects include.
  lib/              The shared code of these tasks.
tools/
  dart/             The analyzer plugin.
  kotlin/           The ktlint rule set.
  repo/             The configuration of the repository checks.
mise-tasks/         The tasks of Hardening itself. The projects do not include them.
docs/decisions/     The architecture decisions, one file each.
```

The specifications of the rules are in `skills/hardening/rules/`, not in
`docs/specs/`: the copy of the skill in a project has only this folder. For
example `rules/order/kotlin.md` and `rules/order/dart.md`.

The projects include `tasks/`, not `mise-tasks/`. When two included folders
have a task with the same name, mise runs the last one and gives no
warning. The `check` of Hardening must not replace the `check` of a project.

## Sources of the rules

The rules come from these sources, from the most general to the most
specific:

1. `skills/hardening/rules/` of Hardening.
2. `~/Documents/dev/CLAUDE.md`.
3. The `CLAUDE.md` of the project.

When two sources do not agree, the level of the rule decides first, then the
rank of the source. The `CLAUDE.md` of Hardening is not a source: it is
about the development of Hardening only.

## Exceptions

An exception uses the native configuration of the tool, outside the managed
blocks. A comment above it gives the reason.

| Tool | Exception for all the project | Exception for one place |
|---|---|---|
| Dart | `rule: false` in the managed `plugins:` block. `hardening:update` keeps it. | `// ignore:` |
| ktlint | A line under a repeated `[*.{kt,kts}]` header, after the managed block. | `@Suppress` |
| Repository checks | A value in `mise.toml`. `hardening:check` reads the file, not the environment. | |

`hardening:check` fails when a rule is off without a reason.

## Managed files

[Decision 0001](decisions/0001-rules-in-a-skill.md) gives the reasons.

`hardening:update` writes these parts. Each one is a block between the
marks `>>> hardening` and `<<< hardening`, in a comment of the format.
Outside the blocks, the project is free.

| File | Block | Place |
|---|---|---|
| `.editorconfig` | The Kotlin configuration. | Before the first section and its comments. |
| `.gitignore` | `.claude/skills/hardening`. | At the end. |
| `analysis_options.yaml` | `tools/hardening/**`. | First in `analyzer.exclude`. |
| `analysis_options.yaml` | The key `hardening`, with the exceptions of the project. | First in `plugins`. |
| `CLAUDE.md` | One line: load the skill `/hardening`. HTML comments mark it: Claude Code drops them. | At the top. |

YAML keys are unique, so `analysis_options.yaml` has two blocks, one under
each key. `update` makes a key that is missing, and `uninstall` removes a
key that stays empty.

`update` also copies the skill of the submodule to `.claude/skills/hardening`.
Git ignores the copy. A link in the skill stays in the skill folder: the copy
has only this folder.

## Behavior of the tasks

- **Languages:** the tasks find the languages from the files in git:
  `pubspec.yaml` at the root, and `*.kt` or `*.kts`. `HARDENING_LANGUAGES`
  in `mise.toml` can set them. With no known language, only the repository
  checks run.
- **Versions:** each task sets its tool versions in its header, for example
  `#MISE tools={ktlint="1.8.0", java="temurin-25"}`. The commit of the
  submodule thus sets the rules, the tools and their versions.
- **Canary:** `hardening:check` checks a file with a known error first. If
  the tool does not find the error, the configuration is wrong, and the
  check fails.
- **Update in two steps:** `hardening:update` moves the submodule first.
  Then it starts the new version of itself to write the files.
- **Portability:** the tasks run with the bash 3.2 of macOS. They do not
  use `sed -i`, `mapfile` or options of GNU only.
- **Local only:** `audit`, `fix`, `uninstall` and `update` stop in the CI.
  The `GITHUB_TOKEN` of the CI cannot read the settings of the
  administration, such as `sha_pinning_required`.
