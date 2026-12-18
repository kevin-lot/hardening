# 0004. A release for each commit of main
- Date: 2026-12-13
- Status: accepted

## Context

- A release was a task of a person: choose the version, push the tag, wait for the end. Two
  projects had no release, and each other project had its own way.
- The user wants each merge to arrive on the computer and on the phone with no work: `dnf`, the IDE
  and Obtainium read the releases.
- The projects had the same tasks with other names and other code: the audit, the check of a tag.

## Decision

### One release for each commit

Each commit of `main` gets one tag and one release, also when it changes only the docs. GitHub
compiles, signs and publishes. A computer makes no release.

### The version

`generated:hardening:create-tag` reads the Conventional Commits since the last release tag. The
highest level wins:

| Commit | Level |
|---|---|
| `<type>!:`, or a footer `BREAKING CHANGE:` | major, also from `0.x` to `1.0.0` |
| `feat:` | minor |
| all the others | patch |

- `main` gets only squash commits. GitHub writes the commits of the pull request in the body, as
  `* type: subject`. The task reads the title and these lines. A pull request named `refactor:` can
  contain a `feat:`.
- The first tag is put by hand: it gives the start of the versions.
- A commit that has a release tag keeps it: a build that runs again makes the same version.
- A commit that is older than the last release tag gets no tag: a release never goes back.
- Only this task chooses the tag. `release.yml` gives its outputs to the other jobs: the version to
  `local:package` in `RELEASE_VERSION`, and the tag to `generated:hardening:create-release`. No
  other task looks for the tag: two searches can give two versions.

### One workflow

`release.yml` runs on a push to `main`: the tag, the full CI, the release, then the publication. It
replaces the run of `ci.yml` on `main`. A tag pushed with the token of a workflow starts no other
workflow, so one workflow does all. Its group has `queue: max`: two close merges give two releases.

### The commands

- `generated:hardening:<task>` is a copy of a task of Hardening, the same in each project: `audit`,
  `create-tag`, `create-release` (decision 0006).
- `local:<task>` comes from the project: `check`, `package` and its other tasks. The rule
  `project-tasks` checks their place, `mise-tasks/local/`.
- `local:package` writes the files of the release in `dist/`, and
  `generated:hardening:create-release` takes all of them.
- The keys, GitHub Pages and the tests on more than one system stay in the workflow of the project.

## Other options

- A release only for `feat:` and `fix:`: the user wants one rule with no exception.
- The title of the squash commit only: in 155 pull requests, the title gave another level 2 times.
  One time the title was wrong: a `refactor:` that contained a new app.
- A check of the title of the pull request: one more rule to follow, and the body gives the level.
- release-please or semantic-release: a release pull request to merge, or Node and its plugins, for
  a calculation of some lines.
- The tag pushed with another token, so that it starts `release.yml`: one more secret.
- The common work in a reusable workflow of Hardening: a person cannot run it on a computer, and
  each project must pin its commit.

## Consequences

- Each merge is public some minutes later. A pull request makes the packages too, so an error shows
  before the merge.
- A tag can have no release, when its checks fail. The next commit gets a new tag.
- A `feat:` that the same pull request removes still gives a minor version.
- The ruleset of the tags `v*` must permit the creation. The docs of GitHub do not tell if the token
  of a workflow can be in its bypass list, and we did not test it.
- actionlint 1.7.12 does not know the key `queue`. `local:hardening:check-code` runs actionlint
  with `-ignore` for this key only.
