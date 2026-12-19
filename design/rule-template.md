---
# The name of the file, without `.md`. Use lowercase words and hyphens.
id: rule-id
# SECURITY, HARD_STYLE or SOFT_STYLE. level_text, in mise-tasks/local/lib/sync.sh, tells what each
# level means, and writes it in each copy of the rule.
level: HARD_STYLE
# The languages that the rule applies to. Use `repository` for a rule of
# the repository, for example a rule of the CI.
languages: [dart, kotlin]
# The files that the rule applies to.
paths: ["**/*.dart", "**/*.kt"]
---

# Rule name

Write the rule in one or two sentences. Write in English ASD-STE100: 20
words or fewer in a sentence, one instruction in each sentence.

## Reason

Tell why the rule is necessary. Give the risk or the cost that it prevents.

## Fix

Tell how to fix the code. Do not name a tool of Hardening: the project does not
have it. The code of a tool names the rule that it checks, with a line
`// hardening-rule: <id>` or `# hardening-rule: <id>`.

## Exceptions

Tell when the rule does not apply. Tell how to turn the rule off, and where
to write the reason.

## When in doubt

Give the question that the agent asks the user. In the CI, the task writes a
warning and continues.
