---
id: github-settings
level: SECURITY
languages: [repository]
paths: [".github/**"]
check: [hardening:audit-github]
---

# GitHub settings

The settings of GitHub Actions in the repository are strict:

- `sha_pinning_required` is `true`: GitHub runs only actions pinned to a
  full SHA.
- `default_workflow_permissions` is `read`: the token of a workflow can only
  read, when the workflow does not ask for more.
- `can_approve_pull_request_reviews` is `false`: a workflow cannot create or
  approve a pull request. It is `true` only when the project has a gh aw
  workflow: a `.lock.yml` in `.github/workflows/`, with its `.md` source in
  git. gh aw opens its pull requests with the token of the workflow, and
  GitHub has one setting to create and to approve a pull request.

## Reason

These settings stop a changed workflow or a changed action before it runs.
The rule of the workflows checks the files. These settings also apply to
the workflows of a pull request.

## Fix

Run `mise run hardening:audit-github` on a computer. Then change the settings in
GitHub: Settings, Actions, General. Only a person changes these settings.

## Exceptions

None. The audit runs only on a computer: the token of the CI cannot read
these settings.

## When in doubt

Ask the user before you change a setting of the repository.
