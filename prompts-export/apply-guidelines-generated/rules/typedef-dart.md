---
id: typedef-dart
level: HARD_STYLE
languages: [dart]
paths: ["**/*.dart"]
---

# Dart typedef

Write a `typedef` only to name a function type. Do not write it for another
type: a class, a number, a text, a collection or a record.

```dart
// Not good
typedef AppleId = int;
typedef Json = Map<String, dynamic>;

// Good
typedef OnProgress = void Function(Duration position, Duration total);
```

## Reason

A `typedef` does not make a type: the compiler reads the type on its right. Thus
it accepts any `int` for an `AppleId`, but the name lets the reader think that
it does not.

A function type is long, and each function of this form is correct there. A
short name helps, and hides nothing.

## Fix

- An identifier, or a value with a constraint: write a value object. See
  [value-objects-dart.md](value-objects-dart.md).
- A record: write an `extension type`. See [record-dart.md](record-dart.md).
- Another type: write the type itself in place of the name.
- A second name of a function `typedef`: use the first name.

## Exceptions

An old name that a public package keeps for its users. Write an `ignore` comment
with the name of the rule: `hardening/typedef_only_for_function`. A comment on
the line above gives the reason.

## When in doubt

Ask the user when you do not know if the value has a constraint.
