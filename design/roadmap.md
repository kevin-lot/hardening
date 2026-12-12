# Roadmap

## One plugin for each language

Hardening is not one program that reads all languages. That costs too much.
Each language gets a small plugin in the linter that its ecosystem already
uses.

| Language | Format | Custom rules | State |
|---|---|---|---|
| Dart | `dart format` | analyzer plugin | Done. |
| GitHub Actions | none | actionlint, zizmor | `hardening:check-code` checks with yq, with no fix: the order of the keys, the gate job `check-all-jobs`, the concurrency, the timeouts and `MISE_LOCKED`. |
| Kotlin | ktlint | ktlint rule set, with autocorrect | Done. Add detekt only for a rule that needs the types. |
| Rust | rustfmt | clippy configuration: `expect_used`, `unwrap_used` | `order-check` (`tools/rust/`, on `syn`) checks the order and `let … else`, with no fix. `hardening:check-code` runs it, and checks the clippy lints of rule no-unwrap. |
| Shell | shfmt | shellcheck | `hardening:check-code` runs shellcheck and shfmt, and checks that `main` is the last function. `hardening:fix-code` runs shfmt. Long options: an ast-grep rule, with the BSD exceptions. |

ast-grep is the cheap layer for all languages. Its rules are YAML, on
tree-sitter, with a `fix`. Use it for simple bans, like a short option.
`order-check` already reads the Rust files, so it bans `let … else`. Do not use it to sort with exceptions: that needs a plugin.

## Which rule comes next

Write a tool rule only when the error is frequent and a tool can decide it.
Leave the other errors to the agent, with `check: []`. On a Flutter app,
`sorted_arguments` found 598 errors: it was worth the cost.

## Agents

1. Bulk fixes: when a rule has no automatic fix, an agent fixes the output
   of the linter. The same rule then checks the fix.
2. A scheduled agent, not done:
   - It runs `hardening:audit-github`.
   - It runs `mise run hardening:prompt apply-guidelines` on each project and opens a pull request.
   - It reads the repeated review findings and proposes a new rule with its
     tests.

## Open points

- The files that the gh-aw agent must not change. First find out how gh-aw
  protects files.
