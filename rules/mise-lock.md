---
id: mise-lock
level: SECURITY
languages: [repository]
paths: ["mise.toml", "mise.lock"]
check: [repository:mise-lock]
---

# mise lock

A project with a `mise.toml` has a `mise.lock` in git. The CI installs the
tools with the lock: `MISE_LOCKED: "1"` in the `env` of `jdx/mise-action`.

## Reason

`mise.lock` keeps the checksum and the download URL of each tool. With
`MISE_LOCKED`, the CI installs only the files of the lock. Do not set
`locked = true` in `mise.toml`: mise then also locks the global tools of
each computer, and they are not in the lock.

## Fix

1. Write the lock: `mise lock`. It also locks the tools of the tasks of
   Hardening. Run it again after `mise run hardening:update`.
2. Add `mise.lock` to git.
3. In the workflow, set `MISE_LOCKED: "1"` in the `env` of the step of
   `jdx/mise-action`.

## Exceptions

None. To turn the check off, write `mise-lock` in `HARDENING_SKIP`, in the
`[env]` of `mise.toml`, with a reason on the line above.

## When in doubt

Ask the user when `mise lock` cannot find a checksum for a tool.
