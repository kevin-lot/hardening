# Align the design docs

## Goal

A developer or an agent finds each design doc of this project from one place, and each piece of
information lives in one file only. The design docs of all the projects look the same.

## Result

- `design/INDEX.md` is the only index of the design docs. It is a list of links and nothing else:
  a description in an index is a copy, and a copy becomes wrong.
- No information is lost. What only an index told is now in the doc of its subject.
- Each link of the project to a design doc works, and `mise run check` passes.

## How to work

Look at the project first. It can have an index with another name, more than one index, or none.
Choose the best way to reach the result for this project.

If the project already has this result, change nothing. Else, work in a worktree, in
`../.worktrees/`, from the last commit of `main` on GitHub, and finish with a pull request. The user
reviews there: tell what you moved, what you removed, and why. Ask a question only when a choice
changes the meaning of a doc. After the merge, remove the worktree and its branch.

## Limits

- Change only what this result needs. Tell the user about the other problems that you see.
- Do not change what a decision says.
- Do not merge without the yes of the user.
