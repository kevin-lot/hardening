# Align the design docs

Make `design/INDEX.md` the only index of the design docs of this project. It is a list of links and
nothing else: a description in an index is a copy, and a copy becomes wrong.

```markdown
# Index

- [architecture.md](architecture.md)
- [decision/0001-first-decision.md](decision/0001-first-decision.md)
- [roadmap.md](roadmap.md)
```

1. If `design/INDEX.md` follows this format, lists each file of `design/`, and nothing links to
   `design/DESIGN.md`, tell the user and stop.
2. Create a worktree from the last commit of `main`. Do not change the folder of the user:

   ```bash
   git fetch origin
   git worktree add --no-track -b docs/align-design ../.worktrees/<project>-align-design origin/main
   ```

   Work only in this worktree. If the branch or the worktree exists, ask the user.
3. If the project has `design/DESIGN.md`, rename it with `git mv design/DESIGN.md design/INDEX.md`.
4. Read each text of the index that is not a link. If the linked file or the `CLAUDE.md` already
   gives the information, remove the text. Else, move the information to the file of its subject,
   then remove it from the index. If no file is the right place, ask the user.
5. Write the index in the format above: one link for each other file of `design/`, with its path
   from `design/` as the text, in the alphabetical order of the paths. No title for a group, no
   table. Remove each link to a file that does not exist.
6. Find the other uses with `git grep --line-number 'DESIGN\.md'`, and make them name
   `design/INDEX.md`. Do not change the `.lock.yml` files: the name there is a setting of gh aw, not
   a link.
7. Compare the links of the index with `git ls-files design`: each file is there one time. Then run
   `mise run check`, and fix each finding of this change.
8. Commit, push the branch and open a pull request. Its text lists each information that moved, with
   its new place, and each information that you removed because another file gives it. Merge only
   when the user says so.
9. After the merge, go back to the main folder. Remove the worktree, then its branch:
   `git worktree remove <path>` and `git branch -D docs/align-design`.

## Limits

- Change only the index, the links to it, and the files that get an information from it.
- In an accepted decision, change only the link.
