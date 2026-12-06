# Strategy

Hardening makes other projects stricter, for the style and for the
security. It holds the rules, the tools that check them, and the mise tasks
that apply them in each project.

## Tools find, agents fix

- A tool check gives the same result each time. It costs nothing to run,
  it is fast, and it can block the CI.
- An agent alone guarantees nothing. Its result changes from one run to the
  next. Each run costs tokens. A fixed error can come back in the next commit.
- So a rule is a ratchet: it keeps what an agent fixed.
- Agents iterate, but each iteration should give a rule when it can, not
  only a fix.

## Layout

```
skills/hardening/   The skill that the projects load.
  SKILL.md          The steps: read the rules, write the code, check it.
  rules/            The rules for the other projects, one rule in each file.
    TEMPLATE.md     The template of a rule.
    index.md        The file that imports each rule.
tasks/
  hardening/        The mise tasks that the projects include.
tools/
  dart/             The analyzer plugin.
  kotlin/           The ktlint rule set.
  repo/             The checks of the repository and the GitHub audit.
mise-tasks/         The tasks of Hardening itself. The projects do not include them.
docs/
```

The projects include `tasks/`, not `mise-tasks/`. When two included folders
have a task with the same name, mise runs the last one and gives no
warning. The `check` of Hardening must not replace the `check` of a project.

## Rules

Each rule is a Markdown file in `skills/hardening/rules/`, in English ASD-STE100. The text
is for the agents. A YAML header is for the tasks:

```yaml
id: no-else
level: HARD_STYLE
languages: [dart, kotlin]
paths: ["**/*.dart", "**/*.kt"]
check: [dart:hardening/no_else, ktlint:hardening:no-else]
```

Below the header, the file gives:

- The rule and its reason.
- The fix, if a tool has one.
- When in doubt: the question that the agent asks the user.

### Levels

| Level | Tool | Exception |
|---|---|---|
| `SECURITY` | Blocks. It always has priority. | In the native configuration of the project, with a reason. |
| `HARD_STYLE` | Blocks. | In the native configuration of the project, with a reason. |
| `SOFT_STYLE` | Gives a warning only. | The `CLAUDE.md` of the project is enough. |

Hardening is strict: most style rules are `HARD_STYLE`.

### Sources

The rules come from these sources, from the most general to the most
specific:

1. `skills/hardening/rules/` of Hardening.
2. `~/Documents/dev/CLAUDE.md`.
3. The `CLAUDE.md` of the project.

When two sources do not agree, the level decides first, then the rank of
the source. The `CLAUDE.md` of Hardening is not a source: it is about the
development of Hardening only.

Each rule that a tool checks is only in `skills/hardening/rules/`.
`~/Documents/dev/CLAUDE.md` keeps the persona and the workflow, and refers
to these rules. This file is
only on one computer: the CI, the cloud agents and the other contributors do
not see it.

### Alerts

When a rule leaves a doubt, the agent asks the user. In the CI, the task
writes a warning (`::warning::`) and continues.

## Exceptions

An exception uses the native configuration of the tool, outside the managed
blocks. A comment above it gives the reason.

| Tool | Exception for all the project | Exception for one place |
|---|---|---|
| Dart | `rule: false` in the managed `plugins:` block. `hardening:update` keeps it. | `// ignore:` |
| ktlint | A line under a repeated `[*.{kt,kts}]` header, after the managed block. | `@Suppress` |
| Repository checks | A value in `mise.toml`. `hardening:check` reads the file, not the environment. | |

`hardening:check` fails when a `SECURITY` or `HARD_STYLE` rule is off
without a reason. It also finds the other ways to turn a rule off:

- `// ignore_for_file:` and `@file:Suppress`.
- `analyzer: exclude:` globs.
- An `.editorconfig` in a subfolder.
- `ktlint_hardening = disabled`.
- A value in `mise.local.toml`.

## In a project

### Install

1. Add the submodule:

   ```bash
   git submodule add git@github.com:kevin-lot/hardening.git tools/hardening
   ```

2. In the `mise.toml` of the project, include the tasks:

   ```toml
   [task_config]
   includes = ["mise-tasks", "tools/hardening/tasks"]
   ```

   `includes` replaces the default folders of mise: keep `mise-tasks` in
   the list.
3. Write the managed files:

   ```bash
   mise run hardening:update
   ```

### Tasks

| Task | What it does | Local | CI (`CI=true`) |
|---|---|---|---|
| `hardening:audit` | Reads the GitHub settings. It changes nothing. | Yes | No |
| `hardening:check` | Checks the code, the repository and the managed files. | Yes | Yes |
| `hardening:fix` | Applies the automatic fixes, to all the project or to the files given. | Yes | No |
| `hardening:uninstall` | Removes the managed blocks and the link to the skill. It keeps the exceptions outside the blocks. | Yes | No |
| `hardening:update` | Moves the submodule to the last commit, then writes the managed files. | Yes | No |

The `check` of the project runs `hardening:check`. The CI runs
`mise run check`.

The audit stays local: the `GITHUB_TOKEN` of the CI cannot read the
settings of the administration, such as `sha_pinning_required`.

### Managed files

[Decision 0003](decisions/0003-rules-in-a-skill.md) gives the reasons.

`hardening:update` writes these parts. Each one is a block between the
marks `>>> hardening` and `<<< hardening`, in a comment of the format.
Outside the blocks, the project is free.

| File | Block | Place |
|---|---|---|
| `.editorconfig` | The Kotlin configuration. | Before the first section. |
| `.gitignore` | `.claude/skills/hardening`. | At the end. |
| `analysis_options.yaml` | `tools/hardening/**`. | First in `analyzer.exclude`. |
| `analysis_options.yaml` | The key `hardening`, with the exceptions of the project. | First in `plugins`. |
| `CLAUDE.md` | One line: load the skill `/hardening`. HTML comments mark it: Claude Code drops them. | At the top. |

YAML keys are unique, so `analysis_options.yaml` has two blocks, one under
each key. `update` makes a key that is missing, and `uninstall` removes a
key that stays empty.

`update` also writes the link `.claude/skills/hardening` to the skill of the
submodule. Git ignores the link. In a project, Claude Code gives the path
of the link as the folder of the skill, so the links in the skill stay in
the skill folder.

`update` stops on a part of the old layout: the long mark, the import line
of `CLAUDE.md`, or a `hardening` key outside a block. The user removes it by
hand.

The project does not check the code of Hardening. Hardening checks its own
code with its own rules, in its own `mise run check`.

### Behavior of the tasks

- **Languages:** the tasks find the languages from the marker files:
  `pubspec.yaml`, `build.gradle.kts`, `Cargo.toml`, `.github/workflows`.
  They show the languages that they find. A value in `mise.toml` can set
  them. With no known language, only the repository checks run.
- **Versions:** each task sets its tool versions in its header, for example
  `#MISE tools={ktlint="1.8.0", java="temurin-25"}`. The commit of the
  submodule thus sets the rules, the tools and their versions.
- **Canary:** `hardening:check` checks a file with a known error first. If
  the tool does not find the error, the configuration is wrong, and the
  check fails.
- **Update in two steps:** `hardening:update` moves the submodule first.
  Then it starts the new version of itself to write the files.
- **Missing submodule:** mise ignores a missing include folder and gives no
  warning. The `check` of the project tests the folder first, and tells the
  user to run `git submodule update --init`.
- **Portability:** the tasks run with the bash 3.2 of macOS. They do not
  use `sed -i`, `mapfile` or options of GNU only.
- **CI cache:** the CI keeps the Gradle cache and the Kotlin build. The key
  is the commit of the submodule.

## One plugin for each language

Hardening is not one program that reads all languages. That costs too much.
Each language gets a small plugin in the linter that its ecosystem already
uses.

| Language | Format | Custom rules | Notes |
|---|---|---|---|
| Dart | `dart format` | analyzer plugin | Done. |
| GitHub Actions | none | actionlint, zizmor | Order of the keys: a `yq` script or ast-grep. |
| Kotlin | ktlint | ktlint rule set, with autocorrect | Done. Add detekt only for a rule that needs the types. |
| Rust | rustfmt | clippy configuration: `expect_used`, `unwrap_used` | Order of the items needs dylint or a small `syn` tool: later. |
| Shell | shfmt | shellcheck | Long options: an ast-grep rule. |

ast-grep is the cheap layer for all languages. Its rules are YAML, on
tree-sitter, with a `fix`. Use it for simple bans, like `let … else` or a
short option. Do not use it to sort with exceptions: that needs a plugin.

## Agents

1. Bulk fixes: when a rule has no automatic fix, an agent fixes the output
   of the linter. The same rule then checks the fix.
2. A scheduled agent:
   - It runs `hardening:audit`.
   - It reviews what no tool can decide: ASD-STE100, "tell why, not what",
     the reason of a business order.
   - It reads the repeated review findings and proposes a new rule with its
     tests.

## Which rule comes next

Write a rule only when the error is frequent and a tool can decide it. Leave
the other errors to a review. On a Flutter app, `sorted_arguments` found 598
errors: it was worth the cost.

## Steps

Steps 1 and 2 go in one version: the projects that use Hardening today
must not break when they move the submodule.

1. Move the code to `tools/`. Create `rules/`, `TEMPLATE.md` and the index.
2. Write `hardening:check`, `hardening:fix`, `hardening:update` and
   `hardening:uninstall`, with the detection of the languages and the
   canary.
3. Check the Dart code of Hardening with its own plugin. Done: the
   `analysis_options.yaml` of `tools/dart` loads the plugin from `.`.
4. Move the rules that a tool checks from `~/Documents/dev/CLAUDE.md` to
   `rules/`. Done: `~/Documents/dev/CLAUDE.md` imports `rules/index.md`.
5. Install Hardening on a first project, and measure. Done on lite-lsp:
   - `hardening:update` takes less than 1 second. The Kotlin check of 391
     files takes 11 seconds, with the build of the rule set.
   - ktlint finds 574 errors: 427 `sorted-functions`, 78
     `short-comments`, 49 `sorted-arguments`, and 20 of layout.
   - The repository rules found the missing Gradle checksum and the
     missing `MISE_LOCKED`.
   - Four fixes of Hardening came from it: Dart only from the root
     `pubspec.yaml`, the reason above an `.editorconfig` section, no check
     of generated files, and the zizmor configuration of the project kept.
6. Write the first `SECURITY` rules. Done:
   - `gradle-checksum`: the `distributionSha256Sum` of the Gradle wrapper.
     `hardening:fix` writes the official checksum.
   - `github-actions-security`: zizmor, with each action pinned to a SHA.
   - `mise-lock`: `mise.lock` in git, and `MISE_LOCKED: "1"` in the CI. A
     `locked = true` in `mise.toml` would also lock the global tools of each
     computer: mise reads `locked_scopes` only in the global configuration.
   - Not done: the files that the gh-aw agent must not change. First find
     out how gh-aw protects files.
7. Write `hardening:audit`. It only reads. Done: `sha_pinning_required`,
   `default_workflow_permissions` and `can_approve_pull_request_reviews`.
8. Add the scheduled agent.

## Open points

- The deploy key for the CI of each project, while Hardening is private.
- A private Hardening breaks the CI of pull requests from forks in a public
  project.
