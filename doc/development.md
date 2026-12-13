# Development

Install the tools with `mise install`, then run all the checks with `mise run local:check`.

## One language

| Folder | Commands |
|---|---|
| `tools/dart/` | `dart test`, `dart analyze` |
| `tools/kotlin/` | `./gradlew test jar`, then `ktlint --format --ruleset=build/libs/hardening-ktlint.jar <files>` |
| `tools/rust/` | `cargo test --locked`, `cargo clippy --all-targets --locked` |

## Test a change in a project

Write the path of this checkout in the `mise.local.toml` of the project. Do not commit this file.

```toml
[task_config]
includes = ["mise-tasks", "/path/to/hardening/tasks", "/path/to/hardening/tasks-rust"]
```

## Update ktlint

Change its version in the three places together: `mise.toml`, `tools/kotlin/build.gradle.kts` and
the `#MISE tools=` headers of the Kotlin tasks. Then run `./gradlew dependencies --write-locks` in
`tools/kotlin/`.
