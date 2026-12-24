# Align the design docs and the user docs

## Goal

A person or an agent finds what to know about this project quickly, and can trust it. The docs are
short, sorted by subject, and true. The docs of all the projects look the same.

- `doc/` is for the persons who use the project.
- `design/` is for the persons and the agents who change the project.

## Result

Each fact has one home, and the docs tell only what the code, the screen and the workflows do not
show. No fact goes away by accident: you keep it, or you remove it on purpose.

| File | What it holds |
|---|---|
| `README.md` | What the project does, one link to `doc/DOC.md`, and the license. About 20 lines. The install and the start are in `doc/`. |
| `CLAUDE.md` | The imports `@README.md` and `@.memory/MEMORY.md`, one link to `design/INDEX.md`, and the instructions that no other file gives. No tree of the files. No rule that `.claude/rules/` already has. |
| `doc/DOC.md` | A list of links, one for each file of `doc/`. |
| `doc/usage.md` | The start, the gestures, the reasons of a refusal, the keyboard. Not what the screen already shows. |
| `design/INDEX.md` | A list of links, one for each file of `design/`. No description and no other text. |
| `design/architecture.md` | The threads, the errors and the choices that the code does not show. No table of the modules. |
| `design/release.md` | Only what the workflows do not tell. |
| `design/roadmap.md` | Only what is not done. |
| `design/feature/<subject>.md` | One file for each subject, such as the branches, and not for each behaviour. |
| `design/decision/NNNN-<subject>.md` | One file for each decision. |

- `README.md`, `CLAUDE.md` and the two indexes always exist: `doc/DOC.md` also when `doc/` has no other
  file. Do not create another file that has nothing to tell. A project keeps its other subjects, such as
  `doc/install.md` or `design/limits.md`, and its subfolders for each app.
- There is no `docs/` or `spec/` folder at the root, and no doc in `.claude/`.
- The docs are in simple English: short sentences, and the main point first.

### Features

Group the behaviours of one subject in one file. Remove a feature that the code does not have
anymore. The template, with its sections in this order:

```markdown
# <Subject>
- Date: YYYY-MM-DD
- Status: draft | accepted

## Context
Why the behaviour is necessary.

## Feature
The behaviour. Use sub-sections, lists and tables for the cases.

## Examples
One good and one bad example at least.
```

### Decisions

- Do not change what an accepted decision says. You can correct its language, its format and its
  links.
- When several decisions have the same subject, or when one is out of date, write a new decision
  that replaces them all, and delete the old files: git keeps them.
- The new number comes after the highest number that this folder ever had, also in the deleted
  files. Never use an old number again.
- Keep only the reasons that the code does not tell, and the options that were refused.
- A new decision is `accepted` when all the ones that it replaces are `accepted`: the merge of the
  user accepts its text. Do not group a `draft` with them, and do not change its status.
- A `rejected` decision becomes an option in "Other options" of the decision of its subject. If its
  subject has no other decision, it stays.
- Delete a decision that another one already replaced. First move its reasons that are still true to
  the decision that replaces it: write a new one if this one is `accepted`.

The template, with its sections in this order:

```markdown
# NNNN. <Subject>
- Date: YYYY-MM-DD
- Status: draft | accepted | rejected

## Context
The problem. What was true before the decision, and why it was not good.

## Decision
What we do. Use sub-sections for the parts of the decision.

## Other options
Each option, and why we did not choose it.

## Consequences
What is true after the decision. The rules for new code.
```

### Public docs

The docs give nothing that helps an attack: the names and the place of the secrets, the setup of the
signing, the tokens and their rights, the tasks of the maintainer. Remove such a fact. In the pull
request and in the messages of the commits, give only the file and the subject, never the content:
they are public too. The user can then write the fact in `.memory/`.

## How to work

Choose the best way to reach the result for this project. These points are necessary:

- Read each file in full before you group it with another one.
- Compare each rule that you write with the code. A summary easily becomes false because it is too
  general: "never" and "always" need a proof in the code.
- Before you finish, read the text of each file that you deleted again. For each fact that was only
  there, find its new home, or remove it on purpose.
- Check each link and each anchor of the docs. Then search the whole project for the name of each
  file that you moved or deleted: the comments of the code, the HTML pages, the build files, the
  packages and the workflows have links too.
- Run `mise run local:check`.

If the project already has this result, change nothing and open no pull request. Another wording is
not a reason for a change: each change must remove a copy, an error or a text that is not useful.

Finish with a pull request. Its text tells what you grouped, what you removed on purpose and why,
each place where the docs and the code did not agree, and what you left. On the computer of the user,
work in a worktree, in `../.worktrees/`, from the last commit of `main` on GitHub, and remove it after
the merge.

When you cannot tell if the doc or the code is right, ask the user. If no user can answer, leave the
text as it is, and tell it in the pull request.

## Limits

- Change only the docs and the links to them. The behaviour of the code does not change. Tell the
  user about the other problems that you see.
- A doc that the code reads, a test checks or a package ships keeps its name and its place. A comment
  that names a doc is only a link: correct it.
- Do not change a generated file: it has `GENERATED` or `DO NOT EDIT` in its first lines.
- `.memory/` is not in git, so you may not see it. Keep its import in `CLAUDE.md`.
- A pull request has 100 files at most, the deleted ones too. Do full subjects, and leave the other
  ones to the next run.
- Do not merge without the yes of the user.
