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
| `declaration_order` | The order of [decision 0002](../../docs/decisions/0002-dart-declaration-order.md). In a class: the constructors, the fields, the getters and setters, then the methods. In a file: the variables, `typedef`, functions, types with their extensions, then the other extensions. |
| `no_else` | An `if` statement has no `else`. The fix removes the `else` when the `if` branch leaves the function or the loop. |
| `short_comments` | A comment has 1 or 2 lines. The rule does not count code blocks and `ignore` comments. |
| `sorted_arguments` | The named arguments are in alphabetical order, without case. `child` and `children` are the last arguments, because Flutter recommends it. A call where a named value runs code is not checked. |
| `sorted_functions` | The functions and methods are in groups: `static`, private `static`, abstract, public (with `@override`), operators, `@protected`, private (`_`). Each group is in alphabetical order. |
| `sorted_parameters` | The named parameters of a declaration: `super.key`, the `required` ones, then the optional ones. Each group is in alphabetical order. |

## Use it

Install Hardening in the project: see the [README](../../README.md).
`mise run hardening:update` sets the plugin in `analysis_options.yaml`. After
it, restart the analysis server.

`dart fix` does not apply the fixes of a plugin. The editor applies them,
but only one fix at a time. `mise run hardening:fix` applies the fixes to
all the files. It obeys the `ignore` comments.

Dart runs the named arguments in the order of the source. Thus the fix
sorts a call only when no named value runs code.

## Disable a rule

Each time, write the reason in a comment on the line above.
`mise run hardening:check` fails when the reason is missing.

### In all the project

In `analysis_options.yaml`, set the rule to `false`.
`mise run hardening:update` keeps this value:

```yaml
plugins:
  hardening:
    diagnostics:
      # The generated API of this project needs the else.
      no_else: false
```

### In one file

Write an `ignore_for_file` comment:

```dart
// Drift makes the columns in the order of the getters.
// ignore_for_file: hardening/declaration_order
```

### In one part of the code

Write an `ignore` comment:

```dart
// The months in calendar order: the picker shows them so.
// ignore: hardening/sorted_arguments
```
