---
name: hardening
description: The rules of Hardening for the code of this project, for the style and for the security. Load it before you change code, and follow its last step when the change is done.
---

# Hardening

1. Before you change code, read [rules/index.md](rules/index.md) and each rule that it imports.
2. Write the code with these rules. When a rule leaves a doubt, ask the user.
3. When the change is done:
   1. Run `mise run hardening:fix`. In Hardening itself, skip this step.
   2. Run `mise run hardening:check`, or `mise run check` in Hardening itself. Fix each finding.
   3. Read the diff again for what no tool checks: each rule with `check: []`, "why, not what" in the comments, ASD-STE100, and the reason of a business order.
