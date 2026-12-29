# Model: `.github/workflows/ci.yml`

This model is for Rust. The text after it tells what changes for each project.

```yaml
# Keys are in alphabetical order, except: `jobs` is the last top-level key, and a job comes after
# the jobs in its needs. Steps keep their execution order.

# A new push to a pull request stops its old run. Each release has its own group: release.yml
# puts the releases in a queue.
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
  # release.yml calls it for each commit of main.
  workflow_call:
    inputs:
      # The version of the release, from create-tag. A pull request has none.
      version:
        default: ""
        required: false
        type: string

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
          install: false
      - env:
          # Only the tool of this task: without it, `mise run` installs all the tools of mise.toml.
          MISE_ENABLE_TOOLS: osv-scanner
        name: Audit
        run: mise run generated:hardening:audit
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
        run: mise run local:check
    timeout-minutes: 45

  # The files of the release. A pull request makes them too: an error shows before the merge.
  package:
    runs-on: ubuntu-latest
    steps:
      # A release without the version of create-tag would publish files of version 0.0.0.
      - if: github.event_name != 'pull_request' && inputs.version == ''
        name: Stop a release without its version
        run: |
          echo "::error::No version: see the outputs of the job create-tag in release.yml."
          exit 1
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          persist-credentials: false
      # No cache: the files come only from this commit.
      - uses: jdx/mise-action@7e2b3c3d1450331892809a84e22e30e3f52c1e92 # v5.5.0
        with:
          cache: false
      - env:
          RELEASE_VERSION: ${{ inputs.version }}
        name: Package
        run: mise run local:package
      - uses: actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9 # v7.0.2
        with:
          if-no-files-found: error
          name: dist-linux
          path: dist/*
    timeout-minutes: 30

  # The only check that the ruleset of main needs, so a new job needs no change of the ruleset.
  # It always runs and fails if a job did not pass: a skipped required check counts as a pass.
  check-all-jobs:
    if: always()
    needs: [audit, check, package]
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
  `contents: read`. A push to `main` starts `release.yml`, which calls this file.
- The jobs `audit`, `check`, `package` and `check-all-jobs`, with these names. The ruleset of
  `main` needs `check-all-jobs`.
- `audit` runs `mise run generated:hardening:audit`, and installs only its tool, with
  `MISE_ENABLE_TOOLS`. The version of osv-scanner is in the copy of the task, from Hardening, not in
  the `mise.toml` of the project. A project without this task in git has no job
  `audit`: the CI cannot run a task that git ignores.
- `check` runs `mise run local:check`, the same command as on a computer. The checks are in the
  task, not in the workflow.
- `package` runs `mise run local:package`. The task writes the files of the release in `dist/`, and
  git ignores this folder. Each artifact of the release has a name that starts with `dist-`.
- `RELEASE_VERSION` gives the version of a release to `local:package`, and to each task that needs
  it. The task looks for no tag. When it is empty or not set, in a pull request or on a computer,
  the version is `0.0.0`, with a build suffix or not.
- The first step of `package` stops a release that has no version: a mapping error in
  `release.yml` would publish files of version `0.0.0`.
- The version of each action, with its SHA. Keep the newer one: if the project is ahead, the model
  is behind.

## Different in each project

- The cache of `check`, and the variables of its build tool:

  | Language | Cache |
  |---|---|
  | Dart and Flutter | `~/.pub-cache`, with `pubspec.lock` in the key |
  | Kotlin with Gradle | `gradle/actions/setup-gradle`, which only `main` writes |
  | Rust | `~/.cargo` and each `target`, with each `Cargo.lock` in the key |

- The system packages that the build needs, the containers, and `timeout-minutes`.
- The matrix of `package`, for example one job for each system.
- The signature, only in a project that has a key: see below.
- The other jobs. Each one is in the `needs` of `check-all-jobs`.
- Another audit, for example `cargo audit`: a step `mise run local:audit` in the job `audit`.

## A project that signs

The signature is a job of this file, after `package`. A pull request signs with a temporary key, and
a release with the real key. The tests of the signed files come after it, so a release tests what it
publishes. A project with no key has no input `release` and no `sign-…` job.

The lines with a `+` go in the model above. The input tells the two cases apart:

```diff
   workflow_call:
     inputs:
+      # For a release, the real key signs. For a pull request, a temporary key signs.
+      release:
+        default: false
+        required: false
+        type: boolean
       version:
+    # No `secrets` key: the Release workflow sends its secrets with `inherit`. Only sign-<what>
+    # reads the key, from the `signing` environment.
```

The job, with the name of what it signs, for example `sign-apk` or `sign-package-repos`:

```diff
+  # Only this job can read the release key: it runs no code of the packages. Without the key, a
+  # release stops here, and nothing is public.
+  sign-<what>:
+    environment: ${{ inputs.release && 'signing' || '' }}
+    needs: package
+    runs-on: ubuntu-latest
+    steps:
+      # The checkout, mise with no cache for a release, and the files of package.
+      - env:
+          MISE_TASK_RUN_AUTO_INSTALL: false
+          SIGNING_KEY: ${{ inputs.release && secrets.SIGNING_KEY || '' }}
+          TEST_KEY: ${{ !inputs.release && '1' || '' }}
+        name: Sign
+        run: mise run local:sign-<what>
+    timeout-minutes: 10
```

- The task `local:sign-<what>` makes a key that it forgets when `TEST_KEY=1`, and stops with a clear
  message when it has no key.
- The key is a secret of the environment `signing`, which accepts only the branch `main`: a pull
  request cannot read it. It is never a secret of the repository, which each job can read.
- `sign-<what>` and the tests of the signed files are in the `needs` of `check-all-jobs`.
- When the release has the signed files, only their artifact is in `dist-*`: the artifact of
  `package` has another name.
- The comment of the input tells each thing that it changes, for example the cache of `package`.
