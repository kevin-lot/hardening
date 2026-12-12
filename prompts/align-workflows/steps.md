# Align the workflows

Make the GitHub Actions workflows of this project follow the models of Hardening. The models come
after these steps. The projects look the same where they can, and each project keeps what is its
own.

1. Create a worktree from the last commit of `main`. Do not change the folder of the user:

   ```bash
   git fetch origin
   git worktree add --no-track -b ci/align-workflows ../.worktrees/<project>-align-workflows origin/main
   ```

   Work only in this worktree. If the branch or the worktree exists, ask the user.
2. Compare each workflow of the project with its model, part by part. Make a list of the
   differences. Put each one in a group:
   - **To align**: the project is behind the model, or different with no reason.
   - **To keep**: the project needs it. Its comment, the `CLAUDE.md` or a decision in `design/`
     gives the reason.
   - **Better than the model**: the other projects need it too, or its version is newer.

   A workflow with no model, like a release, stays as it is. Align only the versions of its actions.
3. Show the list to the user, and wait for the answer. Ask about each difference that is in no
   clear group. Do not remove a job, a permission or a comment with a reason without a yes.
   If no user can answer (`claude --print`), stop after the list.
4. Change the workflows. After a change of the agent, run
   `gh aw compile dependencies-github-agentic-workflow`. Never edit the `.lock.yml` file.
5. Run `mise run check`. Fix each finding of this change. Tell the user about the others.
6. Commit, push the branch and open a pull request. Its text has two lists: what is aligned, and
   what the project keeps, with the reason. Merge only when the user says so.
7. Tell the user the differences that are better than the model: they go in a pull request of
   Hardening, not of this project.
8. After the merge, start the agent once, with the yes of the user: a run costs money, and the
   agent works from `main`. Read its log: it waits for the end of each check.
9. After the merge, go back to the main folder. Remove the worktree, then its branch:
   `git worktree remove <path>` and `git branch -D ci/align-workflows`.

If there is no difference to align, say so and open no pull request. When you stop with no change,
remove the worktree and its branch, as in step 9.

## Limits

- Change only `.github/`, `.gitattributes`, `mise-tasks/audit`, and the docs that describe them.
- Do not change a secret, a ruleset or a setting of GitHub. Tell the user what to change.
- Do not add a job that only another project needs.
