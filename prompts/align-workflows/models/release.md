# Model: `.github/workflows/release.yml`

Each commit of `main` is a release. The text after the model tells what changes for each project.

```yaml
# Each commit of main is a release. This workflow gives it a tag, runs the full CI, then creates the
# GitHub release. A tag or a release made with the token of a workflow starts no other workflow:
# thus all the steps are here.
# Keys are in alphabetical order, except: `jobs` is the last top-level key, and a job comes after
# the jobs in its needs. Steps keep their execution order.

# One release at a time, in the order of the commits. Without the queue, GitHub keeps only the
# last pending run: a commit between two others has no release.
concurrency:
  cancel-in-progress: false
  group: release
  queue: max

env:
  # Install only the files of mise.lock, with their checksums.
  MISE_LOCKED: "1"

name: Release

on:
  push:
    branches: [main]

# Each job gets its own permissions.
permissions:
  contents: read

jobs:
  # The version comes from the Conventional Commits since the last tag. A build that runs again
  # keeps its tag.
  create-tag:
    outputs:
      tag: ${{ steps.tag.outputs.tag }}
      version: ${{ steps.tag.outputs.version }}
    permissions:
      contents: write
    runs-on: ubuntu-latest
    steps:
      # The whole history, tags included. No token in .git: the task uses the API.
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          fetch-depth: 0
          persist-credentials: false
      # The tasks only: they need git and gh.
      - uses: jdx/mise-action@7e2b3c3d1450331892809a84e22e30e3f52c1e92 # v5.5.0
        with:
          cache: false
          install: false
      - env:
          GH_TOKEN: ${{ github.token }}
          MISE_TASK_RUN_AUTO_INSTALL: false
        id: tag
        name: Create the tag
        run: mise run generated:hardening:create-tag
    timeout-minutes: 5

  # The same checks and packages as in the pull request, on the tagged commit.
  ci:
    needs: create-tag
    # actionlint does not know the form `$/` yet, and this call is always in this repository.
    uses: ./.github/workflows/ci.yml # zizmor: ignore[self-repository]
    # Only create-tag chooses the version: the packages get it from here.
    with:
      version: ${{ needs.create-tag.outputs.version }}

  create-release:
    needs: [ci, create-tag]
    permissions:
      contents: write
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          persist-credentials: false
      - uses: jdx/mise-action@7e2b3c3d1450331892809a84e22e30e3f52c1e92 # v5.5.0
        with:
          cache: false
          install: false
      - uses: actions/download-artifact@9000827ccba6bdab643e8b6fd33ac0654aef8333 # v8.0.2
        with:
          merge-multiple: true
          path: dist
          pattern: dist-*
      - env:
          GH_TOKEN: ${{ github.token }}
          MISE_TASK_RUN_AUTO_INSTALL: false
          TAG: ${{ needs.create-tag.outputs.tag }}
        name: Create the release
        run: mise run generated:hardening:create-release "${TAG}"
    timeout-minutes: 10
```

## The same in each project

- The top of the file: the trigger, `concurrency` with its queue, `MISE_LOCKED` and `permissions`.
- The jobs `create-tag`, `ci` and `create-release`, with these names.
- The tasks `generated:hardening:*` of these jobs are in git. A project that does not have them in git
  has no `release.yml` of this model: tell it to the user.
- Only `create-tag` chooses the tag. `ci` gets its `version`, and `create-release` gets its `tag`:
  no other task looks for the tag again.
- The release has all the files of the artifacts `dist-*`. `generated:hardening:create-release`
  writes its notes and chooses the latest release.

## Different in each project

- A project that signs does it in `ci.yml`: see "A project that signs" in its model. The job `ci`
  then sends the secrets and the input:

  ```diff
  +    # Without `inherit`, the key of the `signing` environment is empty in sign-<what>. The called
  +    # workflow is in this repository, at the same commit: no other code gets the secrets.
  +    secrets: inherit
       # actionlint does not know the form `$/` yet, and this call is always in this repository.
  -    uses: ./.github/workflows/ci.yml # zizmor: ignore[self-repository]
  +    uses: ./.github/workflows/ci.yml # zizmor: ignore[secrets-inherit,self-repository]
       with:
  +      release: true
         version: ${{ needs.create-tag.outputs.version }}
  ```
- The jobs that publish somewhere else, for example on GitHub Pages: they come after
  `create-release`.

## Before the first release

The user does these steps once, in GitHub. Tell the user when one is missing.

- A first tag `v<major>.<minor>.<patch>` on a commit of `main`: `create-tag` stops without it.
- For a project that signs: the environment `signing`, only for the branch `main`. The key is a
  secret of this environment, never of the repository.
- The ruleset of the tags `v*` permits the creation, and forbids the update and the deletion.
