# Align the design docs and the user docs

## Goal

A person or an agent finds what to know about this project quickly, and can trust it. The docs of
all the projects look the same.

- `design/` is for the persons and the agents who change the project.
- `doc/` is for the persons who use the project.

## Result

- Each folder has one index: `design/INDEX.md` and `doc/DOC.md`. An index is a list of links and
  nothing else: a description in an index is a copy, and a copy becomes wrong.
- The two folders are separate. The only links between them are from one index to the other.
- In one folder, each detail has one home, the doc of its subject: a number, a format, a list.
  Another doc of the folder that needs it has a link.
- When the two folders need the same detail, each one gives it in a few words, with no link.
- Each doc is clear when a person reads it alone. The rules to follow today are written in the doc
  that describes their subject, for example the architecture. A decision tells why: a rule that is
  in the two is not a copy, and a link to the decision does not replace the rule.
- Each doc agrees with the code of today. A decision, a replaced feature and a report with a date
  tell the past, and stay as they are. The roadmap tells only what is not done.
- No information is lost. What only an index told is now in the doc of its subject.
- Each link to a doc works, and `mise run local:check` passes.

## How to work

Look at the project first. It can have the two folders, only one, or none. Align the folders that
exist, and do not create the other one. An index can have another name, or not exist. Choose the
best way to reach the result for this project.

If the project already has this result, change nothing. Else, work in a worktree, in
`../.worktrees/`, from the last commit of `main` on GitHub, and finish with a pull request. The user
reviews there: tell what you moved, what you removed, and why. Ask a question only when a choice
changes the meaning of a doc, or when a doc and the code do not agree and you cannot tell which one
is right. After the merge, remove the worktree and its branch.

## Limits

- Change only `design/`, `doc/`, and the links to their docs. Tell the user about the other problems
  that you see, also in the code.
- Do not change what a decision says, or its status: the user accepts a decision. You can correct
  its links.
- Do not merge without the yes of the user.
