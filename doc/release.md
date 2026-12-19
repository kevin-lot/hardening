# Release a project

Each commit of `main` gets a tag and a GitHub release. The workflow `release.yml` makes them. Its
model is `prompts/align-workflows/models/release.md`.

## The version

`generated:hardening:create-tag` reads the Conventional Commits since the last tag: the title of
each squash commit, and the commits that its body lists. The highest level wins.

| Commit | `v1.2.3` becomes |
|---|---|
| `feat!: …`, or a footer `BREAKING CHANGE: …` | `v2.0.0` |
| `feat: …` | `v1.3.0` |
| all the others, for example `fix: …` or `docs: …` | `v1.2.4` |

Only this task chooses the tag. `release.yml` gives the version to `local:package` in
`RELEASE_VERSION`, and the tag to `generated:hardening:create-release`. In a pull request,
`RELEASE_VERSION` is empty.

## The files

`local:package`, a task of the project, writes the files in `dist/`.
`generated:hardening:create-release` puts all of them in the release. It fails when `dist/` is
empty, or when the tag does not name the commit of the build.

## The first release

1. In the settings of the repository, set the message of the squash commits to "Default message"
   or to "Pull request title and commit details". The other choices do not keep the commits.
2. Put the first tag on a commit of `main`, then push it: `git tag v0.1.0`, then
   `git push origin v0.1.0`.
3. If a ruleset protects the tags `v*`, permit their creation.
4. For a project that signs, create the environment `signing` in the settings of the repository, and
   permit only the branch `main`. Put the key in the secrets of this environment, not in those of
   the repository: a pull request can read those. Without the key, a release stops before it is
   public.

The first tag has no release: it only gives the start of the versions. The next merge makes the
first release.

## When a release fails

- Run the failed jobs again: the tag stays the same, and a public release does not change.
- Or merge the fix: it gets the next version.
