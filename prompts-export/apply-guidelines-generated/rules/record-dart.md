---
id: record-dart
level: HARD_STYLE
languages: [dart]
paths: ["**/*.dart"]
---

# Dart records

Write a record type only as the representation of an `extension type`. Do not
write it in a `typedef`, a return type, a parameter, a field, a variable or a
type argument. The rule applies to private code too.

Do not read a record with `$1`, `$2`. Give a name to each field.

A record literal without a written type is permitted, for example to read two
values in one `switch`.

```dart
// Not good
typedef CoverRevision = ({Uri artworkUrl, int revision});

(int, FrameHeader)? findFrame(Uint8List bytes) { … }

final size = next.$1;

// Good
extension type CoverRevision._(({Uri artworkUrl, int revision}) _value) {
  CoverRevision({required Uri artworkUrl, required int revision})
    : this._((artworkUrl: artworkUrl, revision: revision));

  Uri get artworkUrl => _value.artworkUrl;

  int get revision => _value.revision;
}

return switch ((finished, paused)) { … };
```

## Reason

Two records with the same fields have the same type. Thus the compiler accepts
one in place of the other, also when a `typedef` gives them two names. An
`extension type` makes two types, and the compiler refuses the mix. It costs
nothing when the program runs: only the record stays.

`$1` does not tell the reader what the value is.

The protection has limits:

- `as` and `dynamic` go through it: the type does not exist when the program
  runs.
- `==`, `hashCode` and `toString` are those of the record. A type that needs
  others is a `class`.

## Fix

Write an `extension type` with a private constructor for the record, a public
constructor with named parameters, and one getter for each field. Name it after
what the values are together, not after their types.

A pattern on the record becomes an object pattern:
`final CoverRevision(:artworkUrl, :revision) = cover;`.

When the record has only one field, use the value itself: see
[value-objects-dart.md](value-objects-dart.md).

## Exceptions

An interface of a package that asks for a record. Write an `ignore` comment
with the name of the rule: `hardening/record_only_in_extension_type` or
`hardening/no_positional_record_getter`. A comment on the line above gives the
reason.

```dart
// The package gives its result as a record.
// ignore: hardening/no_positional_record_getter
```

## When in doubt

Ask the user when you do not find a name for the values together.
