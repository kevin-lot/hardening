# Hardening

The files of this folder are the rules of Hardening. They apply to this project.

- Each rule gives its reason, its tools, its fix and its exceptions. The key `paths` of a rule tells
  the files that it applies to.
- A rule with `check: []` has no tool: check it yourself when you read your diff again.
- When a rule leaves a doubt, ask the user.
- In a project, do not change these files: `mise run hardening:update` writes them again from
  Hardening. In Hardening, they are the source.
- `HARDENING_DIR`, in `mise.local.toml`, is the folder of Hardening on this computer. There,
  `mise run local:check-repos --repo <project>` checks the rules that a tool can check.

## Levels of the rules

Each rule has a level:

- `SECURITY`: obey the rule. Only the native configuration of the project
  can turn it off, with a reason.
- `HARD_STYLE`: obey the rule. Only the native configuration of the project
  can turn it off, with a reason.
- `SOFT_STYLE`: obey the rule, but the `CLAUDE.md` of the project can
  change it.
