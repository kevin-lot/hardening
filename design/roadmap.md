# Roadmap

## One plugin for each language

Hardening is not one program that reads all languages. That costs too much.
Each language gets a small plugin in the linter that its ecosystem already
uses.

| Language | Format | Custom rules | State |
|---|---|---|---|
| Dart | `dart format` | analyzer plugin | Done. |
| GitHub Actions | none | actionlint, zizmor | Order of the keys: a `yq` script or ast-grep. |
| Kotlin | ktlint | ktlint rule set, with autocorrect | Done. Add detekt only for a rule that needs the types. |
| Rust | rustfmt | clippy configuration: `expect_used`, `unwrap_used` | `order-check` (`tools/rust/`, on `syn`) checks the order, with no fix. `hardening:check` runs it. Next: a managed block for the clippy lints. |
| Shell | shfmt | shellcheck | Long options: an ast-grep rule. |

ast-grep is the cheap layer for all languages. Its rules are YAML, on
tree-sitter, with a `fix`. Use it for simple bans, like `let … else` or a
short option. Do not use it to sort with exceptions: that needs a plugin.

## Which rule comes next

Write a tool rule only when the error is frequent and a tool can decide it.
Leave the other errors to the agent, with `check: []`. On a Flutter app,
`sorted_arguments` found 598 errors: it was worth the cost.

## Agents

1. Bulk fixes: when a rule has no automatic fix, an agent fixes the output
   of the linter. The same rule then checks the fix.
2. A scheduled agent, not done:
   - It runs `hardening:audit`.
   - It runs the skill `/hardening` on each project and opens a pull request.
   - It reads the repeated review findings and proposes a new rule with its
     tests.

## Open points

- The files that the gh-aw agent must not change. First find out how gh-aw
  protects files.
- A private Hardening needs a deploy key in the CI of each project.
- A private Hardening breaks the CI of pull requests from forks in a public
  project.
