---
id: value-objects-dart
level: HARD_STYLE
languages: [dart]
paths: ["**/*.dart"]
---

# Dart value objects

Give a type to each identifier, and to each value with a constraint. Do not use
`int` or `String` for them in a parameter, a return type or a field.

Write this type as an `extension type`. Its factory checks the value, and throws
when the value is not correct.

```dart
// Not good
Future<Podcast> openPodcast(int podcastId) { … }

// Good
Future<Podcast> openPodcast(ItunesId id) { … }

extension type const ItunesId._(int value) {
  factory ItunesId(int value) {
    if (value <= 0) {
      throw ArgumentError.value(value, 'value', 'must be positive');
    }
    return ItunesId._(value);
  }

  static ItunesId? tryParse(int value) {
    if (value <= 0) return null;
    return ItunesId._(value);
  }
}
```

Data from outside the program can be wrong: the network, a file, the user. Do
not throw for it. Check it at the entry with `tryParse`, which gives null.

## Reason

An `int` accepts each number: the identifier of another service, a size, a
negative number. With a type for each identifier, the compiler refuses the mix.
With the check in the factory, an error shows where the value is made, not later
in different code.

An `extension type` costs nothing when the program runs: only the value stays.
Thus `as` and `dynamic` go through the protection.

## Fix

Look for the names that end with `Id`, and for the values that the code checks
in more than one place. Write the type, then follow the errors of the compiler.

Make the value at the entry of the program: where it reads the network, the
database or a field of the user. The code inside gets only the type.

Do not write `implements int` or `implements String`: the compiler then accepts
the type where the code asks for an `int` or a `String`.

## Exceptions

- A value without a constraint that the code cannot mix with another one, for
  example the text of a title.
- The code that reads or writes an external format: JSON, SQL, or the interface
  of a package. It makes the type from the value, or reads the value of the
  type.

## When in doubt

Ask the user when you do not know the constraint of the value. Do not invent
one.
