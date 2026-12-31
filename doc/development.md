# Development

Install the tools with `mise install`, then run all the checks with `mise run local:check`.

## One language

| Folder | Commands |
|---|---|
| `tools/dart/` | `dart test`, `dart analyze` |
| `tools/kotlin/` | `jbang test.kt`, `jbang check-kotlin-rules.kt <files>`, `jbang format-kotlin.kt --check <files>` |
| `tools/rust/` | `cargo test --locked`, `cargo clippy --all-targets --locked` |

## Test a change in a project

The tasks of the control tower use the code of this checkout.

```bash
# Check the project with the rules of this checkout. It changes no file.
mise run local:check-rules-on-target --repo <project>
# Write the rules and the tasks of this checkout in a checkout of the project.
mise run local:sync-repos --repo <project>
```

## Change a rule

The source of the rules is `prompts-export/apply-guidelines-generated/rules/`. After a change, run
`mise run local:sync-repos --repo hardening`: it writes the copies of Hardening again.
`mise run local:check` fails when a copy is not as the sync writes it.

## Update the Kotlin parser

Change the version of `kotlin-compiler-embeddable` in the `//DEPS` lines of
`tools/kotlin/src/me/kevinlot/hardening/kotlin/CommandLine.kt`. Then run `mise run local:check`.
