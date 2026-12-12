# Model: `.github/workflows/ci.yml`

This model is for Rust. The text after it tells what changes for each project.

```yaml
# Keys are in alphabetical order, except: `jobs` is the last top-level key, and a job comes after
# the jobs in its needs. Steps keep their execution order.

# A new push to a pull request stops its old run. Each run of `main` has its own group: GitHub
# keeps only one pending run in a group, and a new pending run replaces it.
concurrency:
  cancel-in-progress: ${{ github.event_name == 'pull_request' }}
  group: >-
    ${{ github.workflow }}-${{
    github.event_name == 'pull_request' && github.ref || github.run_id }}

env:
  # Incremental builds only help a developer: in the CI they make the cache larger.
  CARGO_INCREMENTAL: 0
  CARGO_TERM_COLOR: always
  # Install only the files of mise.lock, with their checksums.
  MISE_LOCKED: "1"

name: CI

on:
  pull_request:
  push:
    branches: [main]

# Read only, whatever the default of the repository.
permissions:
  contents: read

jobs:
  # A new advisory makes the CI red: update the crate, or accept the advisory in osv-scanner.toml.
  audit:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          persist-credentials: false
      - uses: jdx/mise-action@7e2b3c3d1450331892809a84e22e30e3f52c1e92 # v5.5.0
        with:
          install_args: osv-scanner
      - env:
          # Without it, `mise run` installs all the other tools of mise.toml.
          MISE_TASK_RUN_AUTO_INSTALL: false
        name: Audit
        run: mise run audit
    timeout-minutes: 10

  check:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          persist-credentials: false
      - uses: jdx/mise-action@7e2b3c3d1450331892809a84e22e30e3f52c1e92 # v5.5.0
      # After mise: its Rust version is in the key (mise.toml).
      - uses: actions/cache@55cc8345863c7cc4c66a329aec7e433d2d1c52a9 # v6.1.0
        with:
          key: cargo-${{ hashFiles('Cargo.lock', 'mise.toml') }}
          path: |
            ~/.cargo/git/db
            ~/.cargo/registry/cache
            ~/.cargo/registry/index
            target
          restore-keys: cargo-
      - name: Check
        run: mise run check
    timeout-minutes: 45

  # The only check that the ruleset of main needs, so a new job needs no change of the ruleset.
  # It always runs and fails if a job did not pass: a skipped required check counts as a pass.
  check-all-jobs:
    if: always()
    needs: [audit, check]
    runs-on: ubuntu-latest
    steps:
      - env:
          RESULTS: ${{ join(needs.*.result, ' ') }}
        name: Every job passed
        run: |
          echo "Results: ${RESULTS}"
          for result in ${RESULTS}; do
            if [[ "${result}" != success ]]; then
              exit 1
            fi
          done
    timeout-minutes: 5
```

## The same in each project

- The top of the file: `concurrency`, `MISE_LOCKED`, the triggers, and `permissions` with only
  `contents: read`.
- The jobs `audit`, `check` and `check-all-jobs`, with these names. The ruleset of `main` needs
  `check-all-jobs`.
- `audit` runs `mise run audit`, and installs only the tools that this task needs, with
  `install_args` and `MISE_TASK_RUN_AUTO_INSTALL`.
- `check` runs `mise run check`, the same command as on a computer. The checks are in the task,
  not in the workflow.
- The version of each action, with its SHA. Keep the newer one: if the project is ahead, the model
  is behind.

## Different in each project

- The cache of `check`, and the variables of its build tool:

  | Language | Cache |
  |---|---|
  | Dart and Flutter | `~/.pub-cache`, with `pubspec.lock` in the key |
  | Kotlin with Gradle | `gradle/actions/setup-gradle`, which only `main` writes |
  | Rust | `~/.cargo` and each `target`, with each `Cargo.lock` in the key |

- The system packages that the build needs, the containers, and `timeout-minutes` of `check`.
- The other jobs, for example the packages. Each one is in the `needs` of `check-all-jobs`.
- The trigger `workflow_call`, when a release workflow calls the CI. The comment of `concurrency`
  then names the release too.
