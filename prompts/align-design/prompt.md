# Align the design docs

## Goal

A developer or an agent who changes this project finds what to know in its design docs, quickly, and
can trust it. The design docs of all the projects look the same.

## Result

- `design/INDEX.md` is the only index of the design docs. It is a list of links and nothing else:
  a description in an index is a copy, and a copy becomes wrong.
- Each detail has one home, the doc of its subject: a number, a format, a list. Another doc that
  needs it has a link.
- Each doc is clear when a person reads it alone. The rules to follow today are written in the doc
  that describes their subject, for example the architecture. A decision tells why: a rule that is
  in the two is not a copy, and a link to the decision does not replace the rule.
- Each design doc agrees with the code of today. A decision and a replaced feature tell the past,
  and stay as they are. The roadmap tells only what is not done. The same error in
  another doc of the project, for example in `doc/`, is corrected too.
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
