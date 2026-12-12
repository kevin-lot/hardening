# Hardening

The rules of Hardening come after these steps. They apply to this project.

1. Before you change code, read the rules.
2. Write the code with these rules. When a rule leaves a doubt, ask the user.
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
