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
| `no_else` | No `else` after an `if` statement. A quick fix removes it when the `if` branch leaves (`return`, `throw`, `rethrow`, `break`, `continue`). | Conventions, no `else` |
| `short_comments` | A comment has 1 or 2 lines. Code blocks in doc comments, and `ignore` comments, do not count. | Conventions, Comments |
| `sorted_arguments` | Named arguments are in alphabetical order. `child` and `children` come last (Flutter's `sort_child_properties_last`). A quick fix sorts them. | Conventions, Order |
| `sorted_functions` | The functions of a file, and the methods of a class, are in alphabetical order. A leading `_` does not count. Getters, setters and operators do not count. A quick fix sorts them, with their doc and annotations. | Conventions, Order |

The rules do not check generated files: a tool writes them again. A file is
generated when its name ends with `.g.dart` (build_runner). If not, it is
generated when a `//` comment in its first 10 lines has `GENERATED` and then
`DO NOT MODIFY` or `DO NOT EDIT` (freezed, drift).

`dart fix` does not apply the quick fixes of a plugin: the editor applies
them one at a time. For `sorted_arguments`, a tool sorts a whole project
(below).

### Use it in a project

The plugin is not on pub.dev, so the project needs a copy of this
repository, for example a git submodule in `tool/hardening`. Then, in
`analysis_options.yaml`:

```yaml
plugins:
  hardening:
    path: tool/hardening/dart
    diagnostics:
      no_else: true
      short_comments: true
      sorted_arguments: true
      sorted_functions: true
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

## Kotlin

A rule set for [ktlint](https://pinterest.github.io/ktlint/), the rule set
`hardening`. ktlint formats the code and runs these rules. The rules came
from the project Lite (lite-lsp).

| Rule | What it checks | Rule of CLAUDE.md |
|---|---|---|
| `hardening:argument-list` | Arguments before a lambda over several lines: one on each line. Other arguments: on the line of the call when they fit. | Conventions, Kotlin |
| `hardening:binary-expression` | An expression of operators is on one line when it fits. An elvis over several lines is a jump: `?:` alone on its line. | Conventions, Kotlin |
| `hardening:chain-wrapping` | A chain is on one line when it fits. If not, each `.` and `?.` starts a line. | Conventions, Kotlin |
| `hardening:expression-body` | An expression body fits on one line. If not, it is a block with a `return`. | Conventions, Kotlin |
| `hardening:no-else` | No `else` after an `if` statement. The fix removes it when the `if` branch leaves. An `if` whose value is used keeps its `else`. | Conventions, no `else` |
| `hardening:short-comments` | A comment has 1 or 2 lines. Code blocks in doc comments, and `noinspection` and `@formatter:` comments, do not count. | Conventions, Comments |
| `hardening:sorted-arguments` | Named arguments are in alphabetical order. A trailing lambda stays last. A list with a positional argument after the named ones stays as it is. | Conventions, Order |
| `hardening:sorted-functions` | The functions of a file, and of a class, are in alphabetical order. Local functions do not count. The fix moves each function with its doc and annotations. | Conventions, Order |
| `hardening:when-entry` | A branch of a `when` is on the line of its `->` when it fits. If not, it is a block. No blank line between the branches. | Conventions, Kotlin |

The rules do not check generated files. A file is generated when it is in a
`build/generated/` folder (KSP, kapt, protobuf). If not, it is generated
when a `//` comment in its first 10 lines has `GENERATED` and then
`DO NOT MODIFY` or `DO NOT EDIT`.

The rules of the conventions are in `rules/`, the layout rules in `layout/`.
The `hardening:standard-*` rules are standard rules of ktlint, changed for
an elvis over several lines and for a call inside a string. They replace
the standard rules that `.editorconfig` disables.

Kotlin runs the arguments in the order of the source. So the fix sorts a
list only when each value runs no code: a literal, a name, a property, a
lambda or a reference. A list with a call in a value, or with a comment
between the arguments, is reported only. A property with a getter that
has an effect is the one risk: run the tests of the project after a fix.

### Use it in a project

Pin the ktlint of Hardening (`ktlint = "1.8.0"` in `mise.toml`): the rule
API of ktlint can change between versions. Copy the Kotlin part of the
[`.editorconfig`](.editorconfig) of Hardening into the `.editorconfig` of
the project. Build the jar once:

```bash
tool/hardening/kotlin/gradlew --project-dir=tool/hardening/kotlin --quiet jar
```

Check, then fix, the whole project:

```bash
ktlint --ruleset=tool/hardening/kotlin/build/libs/hardening-ktlint.jar
```

```bash
ktlint --format --ruleset=tool/hardening/kotlin/build/libs/hardening-ktlint.jar
```

To keep a different order, write the reason next to a suppression:

```kotlin
// The months in calendar order: the picker shows them so.
@Suppress("ktlint:hardening:sorted-arguments")
```

## Development

```bash
mise install
```

```bash
mise run check
```
