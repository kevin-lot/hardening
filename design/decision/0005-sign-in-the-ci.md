# 0005. Sign in the CI
- Date: 2026-12-13
- Status: accepted

## Context

The models of `align-workflows` put the signature in `release.yml`, between the CI and the release.

- `podkast` followed them. `lokal-drive` and `gitree` signed in `ci.yml`, because their test
  installs the packages from the signed repositories.
- Two projects with the same need had two forms. A test of the signed files had no place in the
  first one.

## Decision

Each project that signs does it in `ci.yml`, in a job `sign-<what>` after `package`. The input
`release` of the workflow chooses the key: a temporary one for a pull request, the real one for a
release. The tests of the signed files come after this job.

A project that has no key keeps the simple form: no input, and no secret.

## Other options

- Sign in `release.yml`: `ci.yml` has one mode, and no secret goes to it. But the tests of the
  signed files use only the temporary key, so a problem of the real key shows after the publication.
- Choose the key with `github.event_name`, with no input: the caller does not show what it asks for.
- Let each project choose: the next `align-workflows` then finds a difference with no reason.

## Consequences

- A new test of the signed files is one more job, and its name in the `needs` of `check-all-jobs`.
- `release.yml` calls the CI with `secrets: inherit`, and an exception of zizmor. The key stays in
  the environment `signing`, which accepts only `main`, and only one job names this environment.
- A pull request tests the signature, but not the real key.
