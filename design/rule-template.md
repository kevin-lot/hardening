---
# The name of the file, without `.md`. Use lowercase words and hyphens.
id: rule-id
# SECURITY, HARD_STYLE or SOFT_STYLE. hardening.md, in this folder, tells what each level means.
level: HARD_STYLE
# The languages that the rule applies to. Use `repository` for a rule of
# the repository, for example a rule of the CI.
languages: [dart, kotlin]
# The files that the rule applies to.
paths: ["**/*.dart", "**/*.kt"]
# The tool checks of the rule. A language tool is `<language>:<rule set>/<rule>`,
# for example `kotlin:hardening/no_else` or `rust:clippy/unwrap_used`, or
# `<language>:<tool>` for a tool without rules, as `rust:order-check`. A rule id
# of Hardening is the same in each language, in snake_case. A tool of the
# repository keeps its name: `actionlint`, or a task as `hardening:check-code`.
# Use an empty list when no tool can check the rule: then an agent checks it.
check: [dart:hardening/rule_id, kotlin:hardening/rule_id]
---

# Rule name

Write the rule in one or two sentences. Write in English ASD-STE100: 20
words or fewer in a sentence, one instruction in each sentence.

## Reason

Tell why the rule is necessary. Give the risk or the cost that it prevents.

## Fix

Tell how to fix the code. If a tool has an automatic fix, give the command.

## Exceptions

Tell when the rule does not apply. Tell how to turn the rule off, and where
to write the reason.

## When in doubt

Give the question that the agent asks the user. In the CI, the task writes a
warning and continues.
