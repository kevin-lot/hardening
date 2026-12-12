# Align the design docs

## Goal

A developer or an agent finds each design doc of this project from one place, and each piece of
information lives in one file only. The design docs of all the projects look the same.

## Result

- `design/INDEX.md` is the only index of the design docs. It is a list of links and nothing else:
  a description in an index is a copy, and a copy becomes wrong.
- Each piece of information is in one design doc only. Another doc that needs it has a link.
- Each design doc agrees with the code of today. A decision and a replaced feature tell the past,
  and stay as they are. The roadmap tells only what is not done.
- No information is lost. What only an index told is now in the doc of its subject.
- Each link of the project to a design doc works, and `mise run check` passes.

## How to work

Look at the project first. It can have an index with another name, more than one index, or none.
Choose the best way to reach the result for this project.

If the project already has this result, change nothing. Else, work in a worktree, in
`../.worktrees/`, from the last commit of `main` on GitHub, and finish with a pull request. The user
reviews there: tell what you moved, what you removed, and why. Ask a question only when a choice
changes the meaning of a doc, or when a doc and the code do not agree and you cannot tell which one
is right. After the merge, remove the worktree and its branch.

## Limits

- Change only the docs. Tell the user about the problems that you see in the code.
- Do not change what a decision says, or its status: the user accepts a decision.
- Do not merge without the yes of the user.
