# Align the workflows

## Goal

The GitHub Actions workflows of all the projects look the same where they can: a person who knows
one knows them all, and a good idea goes to each project. This project follows the models of
Hardening, which come after this text, and keeps what is its own.

## Result

- Each workflow that has a model follows it. Each difference that stays has a reason, in a comment,
  in the `CLAUDE.md` or in a decision of the project.
- The other workflows, like a release, keep their content. Their actions have the same versions as
  in the models.
- Each call to a task of Hardening works, in the workflows and in the other files of the project.
- Each `.lock.yml` file comes from `gh aw compile`, not from an edit.
- `mise run check` passes.

## How to work

Look at the project first, and understand why it is different before you change it. A difference
can be late, necessary, or better than the model. When it is better, keep it and tell the user: it
goes in the model, with a pull request of Hardening.

Work in a worktree, in `../.worktrees/`, and finish with a pull request. The user reviews there:
tell what you aligned, and what the project keeps, with the reason. If the project already has this
result, change nothing.

Ask the user before you remove a job, a permission or a protection, and when you do not find the
reason of a difference.

Only a real run shows that the agent works, and it starts from `main`. After the merge, offer to the
user to start it once: a run costs money. Then read its log.

## Limits

- Do not change a secret, a ruleset or a setting of GitHub. Tell the user what to change.
- Do not add a job that only another project needs.
- Do not merge without the yes of the user.
