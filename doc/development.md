# Development

Install the tools with `mise install`, then run all the checks with `mise run local:check`.

## One language

| Folder | Commands |
|---|---|
| `tools/dart/` | `dart test`, `dart analyze` |
| `tools/kotlin/` | `jbang test.kt`, `jbang hardening-kotlin.kt check <files>` |
| `tools/rust/` | `cargo test --locked`, `cargo clippy --all-targets --locked` |

## Test a change in a project

The tasks of the control tower use the code of this checkout.

```bash
# Check the project with the rules of this checkout. It changes no file.
mise run local:check-repos --repo <project>
# Write the rules and the tasks of this checkout in a checkout of the project.
mise run local:sync-repos --path /path/to/project
```

## Change a rule

The source of the rules is `prompts-export/apply-guidelines-generated/rules/`. After a change, run
`mise run local:sync-repos --repo hardening`: it writes the copies of Hardening again.
`mise run local:check` fails when a copy is not as the sync writes it.

## Update ktfmt

Change the version of `com.facebook:ktfmt` in the `//DEPS` lines of
`tools/kotlin/hardening-kotlin.kt` and `tools/kotlin/test.kt`. Give `//KOTLIN` the version of
`kotlin-stdlib` that ktfmt needs. Then run `mise run local:check`: the layout of the projects can
change.
