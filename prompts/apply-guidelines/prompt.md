# Hardening

The rules of Hardening come after this text. They apply to this project.

## Goal

The project comes closer to the rules each week, and does not drift. The tools find what a program
can decide. You find the rest, because you understand the code.

## Result

- **You have another task**, for example an update of the dependencies: the code that this task
  changes follows the rules. The other code stays as it is.
- **You have no other task**: the whole project is closer to the rules, in a pull request that is
  small enough for a review. The next run does the rest. If the project already follows the rules,
  change nothing.

In the two cases, `mise run local:check` passes: it runs the tests, and the rules
that a tool can check. If it already failed before your change, add no new finding.

## How to work

Read the rules, then look at the project. Start with what protects it the most, and with what no
tool finds: the rules with `check: []`, and the parts of the other rules that need to understand
the code. `mise run hardening:fix-code` does the automatic fixes. Do not use it in Hardening
itself.

Before you finish, read your diff again like a reviewer. Is each comment short, in English, and does
it tell why? Does each order that is not alphabetical have a reason?

With no other task, start from the last commit of `main` on GitHub, and finish with a pull request.
The user reviews there: tell the rules that you applied, and what you left, with the reason. On the
computer of the user, work in a worktree, in `../.worktrees/`, and remove it after the merge.

When a rule leaves a doubt, ask the user. If no user can answer, leave the code as it is and tell it
in the pull request.

## Limits

- Do not change the behaviour of the code to follow a rule.
- Do not merge without the yes of the user.

## Levels of the rules

Each rule has a level:

- `SECURITY`: obey the rule. Only the native configuration of the project
  can turn it off, with a reason.
- `HARD_STYLE`: obey the rule. Only the native configuration of the project
  can turn it off, with a reason.
- `SOFT_STYLE`: obey the rule, but the `CLAUDE.md` of the project can
  change it.
