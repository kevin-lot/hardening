# Hardening

These rules come from Hardening. They apply to this project.

- Each rule gives its reason, its fix and its exceptions. The key `paths` of a rule tells the files
  that it applies to.
- Apply each rule when you write the code, and check it when you read your diff again. Hardening
  checks the project later with its own tools: the project does not have them.
- When a rule leaves a doubt, ask the user.
- Their copies are in `.claude/rules/hardening/`. Do not change a copy: `mise run
  local:hardening:update` writes them again from the source, `prompts/apply-guidelines/rules/` of
  Hardening.
- `hardening:check-code` and `hardening:fix-code` are tasks of Hardening. Run them on a project
  from the folder of Hardening, `HARDENING_DIR` in `mise.local.toml`:
  `mise run local:check-repos --repo <project>` and `mise run local:fix-repos --repo <project>`.
- `mise-tasks/local/hardening/` holds copies of the tasks of Hardening that the CI of a project
  runs, for example `local:hardening:audit`.

## Levels of the rules

Each rule has a level:

- `SECURITY`: obey the rule. Only the native configuration of the project
  can turn it off, with a reason.
- `HARD_STYLE`: obey the rule. Only the native configuration of the project
  can turn it off, with a reason.
- `SOFT_STYLE`: obey the rule, but the `CLAUDE.md` of the project can
  change it.
