# Strategy

How Hardening grows to many languages, and how it works with AI agents.

## Tools find, agents fix

- A tool check gives the same result each time. It costs nothing to run,
  it is fast, and it can block the CI.
- An agent alone guarantees nothing. Its result changes from one run to the
  next. Each run costs tokens. A fixed error can come back in the next commit.
- So a rule is a ratchet: it keeps what an agent fixed.
- Agents iterate, but each iteration should give a rule when it can, not
  only a fix.

## One plugin for each language

Hardening is not one program that reads all languages. That costs too much.
Each language gets a small plugin in the linter that its ecosystem already
uses.

| Language | Format | Custom rules | Notes |
|---|---|---|---|
| Dart | `dart format` | analyzer plugin | Done. |
| GitHub Actions | none | actionlint | Order of the keys: a `yq` script or ast-grep. |
| Kotlin | ktlint | ktlint rule set, with autocorrect | Add detekt only for a rule that needs the types, or for a baseline. Konsist tests the architecture, with no fix: optional. Pin the ktlint version: its rule API can change. |
| Rust | rustfmt | clippy configuration: `expect_used`, `unwrap_used` | Order of the items needs dylint or a small `syn` tool: later, it costs more. |
| Shell | shfmt | shellcheck | Long options: an ast-grep rule. |

What Hardening writes for each language:

- Dart: the analyzer plugin and the `sort_arguments` CLI. A plugin fix
  applies to one list at a time, so the CLI sorts a whole project.
- Kotlin: one ktlint rule set. `ktlint --format` applies all the fixes to a
  whole project, so no CLI is necessary.

ast-grep is the cheap layer for all languages. Its rules are YAML, on
tree-sitter, with a `fix`. Use it for simple bans, like `let … else` or a
short option. Do not use it to sort with exceptions: that needs a plugin.

## Where the agents work

1. Claude Code hooks. A `PostToolUse` hook runs the linter on the changed
   file and gives the errors to the agent. A `Stop` hook runs
   `mise run check`. The rules are then the feedback loop of the agent while
   it writes code.
2. Bulk fixes. When a rule has no automatic fix, an agent fixes the linter
   output. The same rule then checks the fix.
3. Scheduled agents, with gh-aw or `/schedule`:
   - They review what no tool can decide: ASD-STE100, "tell why, not what",
     the reason of a business order.
   - They grow Hardening. They read the repeated review findings and propose
     a new rule with its tests.

## Which rule comes next

Write a rule only when the error is frequent and a tool can decide it. Leave
the other errors to a review. On a Flutter app, `sorted_arguments` found 598
errors: it was worth the cost.

Next step: Kotlin with ktlint only, and one rule, `sorted_arguments`, on
a small Kotlin project. One tool formats and checks, so no two styles
conflict. Measure the real cost before more rules.
