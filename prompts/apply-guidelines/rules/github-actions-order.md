---
id: github-actions-order
level: HARD_STYLE
languages: [repository]
paths: [".github/workflows/*.yml", ".github/workflows/*.yaml"]
check: [hardening:check-code]
---

# GitHub Actions order

The keys of each map of a workflow are in alphabetical order, without case.
Two exceptions:

- `jobs` is the last key of the file.
- A job comes after the jobs in its `needs`. Jobs at the same depth of
  `needs` are in alphabetical order.

The steps keep their order: it is the order of execution (reason 1 of the
rule order).

## Reason

One order for all the workflows: the reader finds a key without a search.
The order of the jobs follows the order in which they run.

## Fix

Move the keys that `hardening:check-code` reports. A step starts with its first
key in alphabetical order, for example `- env:`, then `name:`, then `run:`.
The tool has no automatic fix: a fix would move the comments.

## Exceptions

A file that a tool writes, for example the `.lock.yml` of gh aw. To turn the
check off, write `github-actions-order` in `HARDENING_SKIP`, in the `[env]`
of `mise.toml`, with a reason on the line above.

## When in doubt

Ask the user when a key holds a business order.
