# Align the workflows

## Goal

The GitHub Actions workflows of all the projects look the same where they can: a person who knows
one knows them all, and a good idea goes to each project. This project follows the models of
Hardening, which come after this text, and keeps what is its own.

## Result

- Each workflow that has a model follows it. Each difference that stays has a reason, in a comment,
  in the `CLAUDE.md` or in a decision of the project.
- The other workflows, and the jobs that only this project has, keep their content. Their actions are
  not older than in the models.
- The project has no agent: no gh aw workflow, and nothing that only serves one.
- The tasks of the project are in `mise-tasks/local/`, and no task of the project does only the work
  of a task of Hardening.
- Each call to a task works, in the workflows and in the other files of the project.
- `mise run local:check` passes.

## How to work

Look at the project first, and understand why it is different before you change it. A difference
can be late, necessary, or better than the model. When it is better, keep it and tell the user: it
goes in the model, with a pull request of Hardening.

If the project already has this result, change nothing. Else, work in a worktree, in
`../.worktrees/`, from the last commit of `main` on GitHub, and finish with a pull request. The user
reviews there: tell what you aligned, and what the project keeps, with the reason. After the merge,
remove the worktree and its branch.

Ask the user before you remove a job, a permission, a protection or a comment that gives a reason,
and when you do not find the reason of a difference.

## Limits

- Change only what this result needs. Tell the user about the other problems that you see.
- Do not change a secret, a ruleset or a setting of GitHub. Tell the user what to change.
- Do not add a job that only another project needs.
- Do not merge without the yes of the user.
