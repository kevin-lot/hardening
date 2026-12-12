# Roadmap

Only what is not started. Remove an item when its work starts.

## Tool rules

Write a tool rule only when the error is frequent and a tool can decide it.
Leave the other errors to the agent, with `check: []`.

- Shell: an ast-grep rule for the long options, with the BSD exceptions.
  ast-grep is for simple bans, with a `fix`. Do not use it to sort with
  exceptions: that needs a plugin.
- Kotlin: detekt, only for a rule that needs the types.

## A scheduled agent

- It runs `hardening:audit-github`.
- It reads the repeated review findings and proposes a new rule with its
  tests.
