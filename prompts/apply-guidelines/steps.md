# Hardening

The rules of Hardening come after these steps. They apply to this project.

## Your task

- **You have another task**, for example an update of the dependencies: do this task. Apply the
  rules only to the code that it changes.
- **You have no other task**: bring the whole project closer to the rules, then open a pull
  request. The user reviews the pull request, not each change.

## With no other task

1. Work on a new branch from the last commit of `main`. On the computer of the user, create a
   worktree for it: do not change the folder of the user.
2. Look for the code that does not follow the rules. Start with what no tool finds: the rules with
   `check: []`, and the parts of the other rules that need to understand the code.
   `hardening:check-code` already finds the rest.
3. Fix the `SECURITY` rules first, then `HARD_STYLE`, then `SOFT_STYLE`. Keep the pull request
   small enough for a review: the next run does the rest.
4. Do not change the behaviour of the code. If a fix needs it, leave the code as it is and tell it
   in the pull request.
5. Make one commit for each rule. In the pull request, list the rules applied, and what you left
   with the reason. Do not merge.

If the project follows the rules, change nothing and open no pull request.

## For each change

1. Before you change code, read the rules.
2. Write the code with these rules. When a rule leaves a doubt, ask the user. If no user can
   answer, leave the code as it is and tell it in the pull request.
3. When the change is done:
   1. Run `mise run hardening:fix-code`. In Hardening itself, skip this step.
   2. Run `mise run hardening:check-code`, or `mise run check` in Hardening itself. Fix each finding.
   3. Read the diff again for what no tool checks: each rule with `check: []`, "why, not what" and English in the comments, ASD-STE100, and the reason of a business order.

## Levels of the rules

Each rule has a level:

- `SECURITY`: obey the rule. Only the native configuration of the project
  can turn it off, with a reason.
- `HARD_STYLE`: obey the rule. Only the native configuration of the project
  can turn it off, with a reason.
- `SOFT_STYLE`: obey the rule, but the `CLAUDE.md` of the project can
  change it.
