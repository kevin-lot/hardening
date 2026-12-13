# Release a project

Each commit of `main` gets a tag and a GitHub release. The workflow `release.yml` makes them:
`mise run hardening:prompt align-workflows --model opus` adds it to the project.

## The version

`hardening:create-tag` reads the Conventional Commits since the last tag: the title of each squash
commit, and the commits that its body lists. The highest level wins.

| Commit | `v1.2.3` becomes |
|---|---|
| `feat!: …`, or a footer `BREAKING CHANGE: …` | `v2.0.0` |
| `feat: …` | `v1.3.0` |
| all the others, for example `fix: …` or `docs: …` | `v1.2.4` |

## The files

`local:package`, a task of the project, writes the files in `dist/`. `hardening:create-release` puts
all of them in the release. It fails when `dist/` is empty.

## The first release

1. Set the squash merge of GitHub to keep the commits: "Default to pull request title and commit
   details", or the title of the commit with its details.
2. Put the first tag on a commit of `main`, then push it: `git tag v0.1.0`, then
   `git push origin v0.1.0`.
3. If a ruleset protects the tags `v*`, permit their creation.

## When a release fails

- Run the failed jobs again: the tag stays the same, and a public release does not change.
- Or merge the fix: it gets the next version.
