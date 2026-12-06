---
id: order
level: HARD_STYLE
languages: [all]
paths: ["**/*"]
check:
  - dart:hardening/declaration_order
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

The declarations of a file and of a type have an order of kinds. In
each kind, the items are in alphabetical order, except where the table
says that they keep their order.

### Kotlin

| Place | File | Class |
|---|---|---|
| 1 | Properties and `const`: they keep their order | `companion object` |
| 2 | `typealias` | Properties and `init` blocks: they keep their order |
| 3 | Functions | Secondary constructors: they keep their order |
| 4 | Classes, objects and interfaces | Functions |
| 5 | Extension functions, by type and then by name | Nested classes, objects and interfaces |
| 6 | | Extension functions, by type and then by name |

The functions are in groups, in this order:

1. `abstract`, and a function of an interface without a body.
2. Public: also `open`, `override` and `internal`.
3. `protected`.
4. `private`.

```kotlin
const val MAX = 3
private val cache = mutableMapOf<String, Int>()

typealias Id = String

fun parse(text: String): Doc = Doc(text)

private fun clean(text: String) = text.trim()

open class Doc(val text: String) {
    companion object {
        fun empty() = Doc("")
    }

    val size = text.length

    constructor() : this("")

    open fun render() = text

    override fun toString() = text

    fun words() = text.split(" ")

    protected fun hook() {}

    private fun trim() = text.trim()

    class Page(val number: Int)
}

fun Int.pad() = toString().padStart(3)

fun String.slug() = lowercase()
```

### Dart

| Place | File | Class |
|---|---|---|
| 1 | The declarations keep their place; the types are sorted in their places | Constructors and factories: they keep their order |
| 2 | Extensions, at the end, by name | Fields: they keep their order |
| 3 | | Methods, getters, setters and operators |

The functions are in groups, in this order:

1. `static`.
2. `static`, with a name that starts with `_`.
3. Abstract: a method without a body.
4. Public: also `@override`.
5. A name that starts with `_`.

A getter and its setter have the same name: they stay together.

```dart
const max = 3;

class Doc implements Store {
  Doc(this.text);

  factory Doc.empty() => Doc('');

  final String text;

  static Doc zero() => Doc('0');

  @override
  Doc load() => this;

  void render() {}

  int get size => text.length;

  void _trim() {}
}

abstract class Store {
  Doc load();
}

extension Slug on String {
  String slug() => toLowerCase();
}
```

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
