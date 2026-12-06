---
id: order
level: HARD_STYLE
languages: [all]
paths: ["**/*"]
check:
  - dart:hardening/sorted_arguments
  - dart:hardening/sorted_functions
  - ktlint:hardening:declaration-order
  - ktlint:hardening:sorted-arguments
  - ktlint:hardening:sorted-functions
---

# Order

Sort alphabetically everything that has an order: lists, keys, files,
imports, fields, variants, arguments, branches, and items in a file. The
alphabetical order needs no reason.

The functions of a file and of a type are in groups. Each group is in
alphabetical order. The groups come in this order:

| Order | Kotlin | Dart |
|---|---|---|
| 1 | | `static` |
| 2 | | `static`, with a name that starts with `_` |
| 3 | `abstract`, and a function of an interface without a body | Method without a body |
| 4 | `override` | `@override` |
| 5 | Public | Public |
| 6 | `internal` | |
| 7 | `protected` | |
| 8 | `private` | Name that starts with `_` |

- In Dart, getters, setters and operators are functions. A getter and its
  setter have the same name: they stay together.
- In a Kotlin file, the functions come before the classes and the objects.
- In a Kotlin class, the companion object is the first declaration. In an
  enum, it comes after the entries.

## Reason

One order for all the code: the reader finds an item without a search. A
diff shows only real changes.

## Fix

Sort the items. The tools sort the named arguments and the functions. Apply
the rule to new files and to the lines that you change. Do not sort a full
file when the user did not ask for it.

## Exceptions

A different order needs one of these reasons, and no other reason:

1. The execution needs it: steps that run one after the other, for example
   CI steps, function bodies, SQL statements and scripts.
2. A format reads by position: a wire format, a file format, or the
   positional arguments of an external API.
3. A business order that the program uses. The domain has its own order,
   and the program compares the values in this order, for example the rank
   of playing cards. Or the program shows the values in this order, for
   example the months of a calendar. The user or a written spec can also
   set an order. Write a comment that names the order and tells how the
   program uses it. If the program does not use the order, sort
   alphabetically. Never invent a business order.
4. A rule of the language: see the rules of the language.

## When in doubt

Ask the user when you do not know if the program uses a business order.
