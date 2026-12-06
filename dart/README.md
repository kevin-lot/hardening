# Hardening for Dart

Hardening for Dart is an analyzer plugin. The editor, `dart analyze` and
`flutter analyze` show its warnings.

The rules do not check generated files. A file is a generated file when one
of these conditions is true:

- Its name ends with `.g.dart`.
- A comment in its first 10 lines has `GENERATED`, `DO NOT EDIT` or
  `DO NOT MODIFY`.

## Rules

| Rule | What it checks |
|---|---|
| `no_else` | An `if` statement has no `else`. The fix removes the `else` when the `if` branch leaves the function or the loop. |
| `short_comments` | A comment has 1 or 2 lines. The rule does not count code blocks and `ignore` comments. |
| `sorted_arguments` | The named arguments are in alphabetical order. `child` and `children` are the last arguments, because Flutter recommends it. |
| `sorted_functions` | The public functions and methods come first, then the private functions and methods (`_`). Each group is in alphabetical order. The rule does not count getters, setters and operators. |

## Use it

1. Add these lines to `analysis_options.yaml`:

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

2. Restart the analysis server.

## Sort the named arguments of a project

`dart fix` does not apply the fixes of a plugin. The editor applies them,
but only one fix at a time. To sort the named arguments of all the files,
use the sort tool.

> [!WARNING]
> Dart runs the named arguments in the order of the source. The sort can
> change the behavior of the code.

1. Get the packages of the tool:

   ```bash
   dart pub get --directory=tool/hardening/dart
   ```

2. Sort the named arguments in the `lib` and `test` folders:

   ```bash
   dart tool/hardening/dart/bin/sort_arguments.dart lib test
   ```

3. Run the tests of the project.

## Disable a rule

To keep a different order, write an `ignore` comment. Write the reason on
the line above it:

```dart
// The months in calendar order: the picker shows them so.
// ignore: hardening/sorted_arguments
```
