---
id: order
level: HARD_STYLE
languages: [all]
paths: ["**/*"]
check:
  - dart:hardening/declaration_order
  - dart:hardening/sorted_arguments
  - dart:hardening/sorted_functions
  - dart:hardening/sorted_parameters
  - ktlint:hardening:declaration-order
  - ktlint:hardening:sorted-arguments
  - ktlint:hardening:sorted-functions
  - rust:order-check
---

# Order

Sort alphabetically everything that has an order: lists, keys, files,
imports, fields, variants, arguments, branches, and items in a file. The
alphabetical order needs no reason.

The declarations of a file and of a type have an order of kinds. In
each kind, the items are in alphabetical order. An item keeps its place
only when a move can change the behaviour.

### Kotlin

[The Kotlin order](order/kotlin.md) gives the
full order and its reasons. In short:

- File: properties, type aliases, functions, classes, then the extensions of
  other types. Each class is followed by its extensions.
- Class: companion object, constructors, properties, functions, nested
  classes, then member extensions.
- Properties: `const`, `lateinit`, the properties with an initializer and
  the `init` blocks in their order, then the others.
- Functions and classes: `abstract`, public, `internal`, `protected`, then
  `private`. The classes also follow their kind.
- Names: without case. Overloads: by their parameters.

```kotlin
const val MAX = 3

private val names = mutableMapOf<String, Int>()

typealias Id = String

fun parse(text: String): Doc = Doc(text)

internal fun load(id: Id) = parse(id)

private fun clean(text: String) = text.trim()

sealed interface Shape

open class Doc(val text: String) {
    companion object {
        fun empty() = Doc("")
    }

    constructor() : this("")

    lateinit var cache: String

    val size = text.length

    open val title: String get() = text

    open fun render() = text

    override fun toString() = text

    fun words() = text.split(" ")

    protected fun hook() {}

    private fun trim() = text.trim()

    class Page(val number: Int)

    private fun String.wrap() = chunked(80)
}

val Doc.isEmpty get() = text.isEmpty()

fun Doc.lines() = text.lines()

fun Doc?.orEmpty() = this ?: Doc()

private class Cache

fun Int.pad() = toString().padStart(3)

fun String.slug() = lowercase()
```

### Dart

[The Dart order](order/dart.md) gives the
full order and its reasons. In short:

- File: variables, `typedef`, functions, types, then the extensions of other
  types. Each type is followed by its extensions.
- Class: constructors, fields, getters and setters, then methods.
- Fields: `static const`, `static`, `late`, the fields with an initializer
  in their order, then the others.
- Methods: `static`, abstract, public, operators, `@protected`, then
  private.
- Named parameters: `super.key`, `required`, then the others.

```dart
const max = 3;

final _names = <String, int>{};

typedef Id = String;

Doc parse(String text) => Doc(text, id: text);

String _clean(String text) => text.trim();

sealed class Shape {}

class Doc {
  Doc(this.text, {required this.id, this.title});

  factory Doc.empty() => Doc('', id: '');

  static const zero = 0;

  late final words = text.split(' ');

  final String id;

  final String text;

  final String? title;

  int get size => text.length;

  static Doc join(Doc a, Doc b) => Doc(a.text + b.text, id: a.id);

  String render() => text;

  @override
  String toString() => text;

  bool operator <(Doc other) => size < other.size;

  String _trim() => text.trim();
}

extension DocLines on Doc {
  List<String> get lines => text.split('\n');
}

class _Cache {}

extension Slug on String {
  String slug() => toLowerCase();
}
```

### Rust

`order-check` checks the order of the Rust code. Its rules are in
`tools/rust/README.md` of Hardening. In short:

- File: `mod` and `use`, constants and statics, type aliases, types, then
  functions. The `tests` module is the last item.
- Each type is followed by its `impl` blocks: the inherent `impl` first.
- In each group: the public items first, then the private items.
- `self` is the first argument. A catch-all arm (`_`) is the last arm.
- Match arms that can overlap or that have a guard keep their order.
- An external trait sets the order of the arguments of its methods.
- A `macro_rules!` comes before its first use.
- `#[derive(PartialOrd, Ord)]` compares in the order of the variants or
  fields. Use it only for a business order (reason 3).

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
