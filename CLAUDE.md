# Hardening

The design docs are listed in `design/INDEX.md`. Read the decisions there before you change the
managed blocks or the prompts, and the roadmap before you add a tool rule.

- A new rule is a new file in `prompts/apply-guidelines/rules/`, from `design/rule-template.md`.
  Do not list the rules in another file.
- After a change of a rule or of a copied task, run `mise run local:hardening:update`: it writes the
  copies of Hardening again, in `.claude/rules/hardening/` and `mise-tasks/local/hardening/`.
- The doc comment of a tool rule names its rule file. The `check` list of the rule file names the
  tool rule.
- Each tool rule has tests: one good and one bad example at least, and one for each exception.
- Before the merge of a stricter tool rule, run `mise run local:check-repos` on the projects of
  `repo.toml`. Give the user the number of findings for each one.
- A fix changes only the order or the layout, never the behaviour.
- The `prompt.md` of a prompt gives a goal, a result and limits, not a list of steps: Claude chooses
  how to work.
- To change a workflow of all the projects, change its model in `prompts/align-workflows/models/`
  first. Then the user runs `align-workflows` in each project.

@.memory/MEMORY.md
