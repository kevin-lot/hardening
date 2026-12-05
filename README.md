# Hardening

Checks for the coding rules of all my projects. The rules are in
`~/Documents/dev/CLAUDE.md`; Hardening makes a tool check them.

How Hardening grows to more languages, and how it works with AI agents:
[docs/strategy.md](docs/strategy.md).

## Dart

An analyzer plugin. Its warnings show in the editor, in `dart analyze` and
in `flutter analyze`.

| Rule | What it checks | Rule of CLAUDE.md |
|---|---|---|
| `sorted_arguments` | Named arguments are in alphabetical order. `child` and `children` come last (Flutter's `sort_child_properties_last`). A quick fix sorts them. | Conventions, Order |
| `short_comments` | A comment has 1 or 2 lines. Code blocks in doc comments, and `ignore` comments, do not count. | Conventions, Comments |

The rules do not check generated files: a tool writes them again. A file is
generated when a `//` comment in its first 10 lines has `GENERATED` and then
`DO NOT MODIFY` or `DO NOT EDIT`.

### Use it in a project

The plugin is not on pub.dev, so the project needs a copy of this
repository, for example a git submodule in `tool/hardening`. Then, in
`analysis_options.yaml`:

```yaml
plugins:
  hardening:
    path: tool/hardening/dart
    diagnostics:
      short_comments: true
      sorted_arguments: true
```

Restart the analysis server of the editor after a change to `plugins`.

### Sort a whole project at once

The quick fix sorts one list at a time. To sort all the files of a project:

```bash
dart pub get --directory=tool/hardening/dart
```

```bash
dart tool/hardening/dart/bin/sort_arguments.dart lib test
```

A comment on the lines above an argument moves with it. A list with a
comment at the end of a line stays as it is. Generated files stay as they
are.

Changing the order of named arguments changes the order in which Dart
runs them. Run the tests of the project after it.

To keep a different order, write the reason next to an ignore comment:

```dart
// The months in calendar order: the picker shows them so.
// ignore: hardening/sorted_arguments
```

### In the CI

The deploy key of this repository can read Hardening only, not the project.
So the CI gets the project as usual, then the commit of the submodule with
the key (a secret of the project):

```yaml
- uses: actions/checkout@<sha> # v7
  with:
    persist-credentials: false
- name: Find the commit of Hardening
  id: hardening
  run: echo "sha=$(git rev-parse HEAD:tool/hardening)" >> "${GITHUB_OUTPUT}"
- uses: actions/checkout@<sha> # v7
  with:
    path: tool/hardening
    persist-credentials: false
    ref: ${{ steps.hardening.outputs.sha }}
    repository: kevin-lot/hardening
    ssh-key: ${{ secrets.HARDENING_DEPLOY_KEY }}
```

## Development

```bash
mise install
```

```bash
mise run check
```
