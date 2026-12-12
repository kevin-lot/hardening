# Design of Hardening

How Hardening is built, why, and what comes next. Each file of `design/` is in this list.

Each language has a small plugin, in the linter that its ecosystem already uses. One program that
reads all the languages costs too much.

| File | Subject |
|---|---|
| [decision/0001-rules-in-a-skill.md](decision/0001-rules-in-a-skill.md) | The skill carries the rules, and marks delimit each managed part. |
| [decision/0002-a-task-folder-for-each-language.md](decision/0002-a-task-folder-for-each-language.md) | A task folder for each language: a project includes the languages that Hardening checks. |
| [decision/0003-tasks-from-a-git-include.md](decision/0003-tasks-from-a-git-include.md) | Draft: the tasks of Hardening come from a `git::` include of mise, and `mise run hardening:prompt <name>` gives the rules to Claude in its prompt. |
| [roadmap.md](roadmap.md) | What comes next: the tool rules and the weekly agent for the rules. |
