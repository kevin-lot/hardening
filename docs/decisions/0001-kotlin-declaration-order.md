# 0001. Kotlin declarations have one strict order that never changes the behaviour

- Date: 2026-12-06
- Status: accepted
- Pull request: none

## Context

The rule [order](../../skills/hardening/rules/order.md) sorts everything in alphabetical order.
Before this decision, the Kotlin tools sorted only the functions: public, then private.
The other declarations had no order.

The official Kotlin conventions do not sort by name.
They put the companion object last, and they keep related functions together.
A reader must then search a long file for a declaration.

A sort can also change the behaviour of the code:

- Kotlin initializes the properties in the order of the text.
- Kotlin runs the arguments of a call in the order of the text.
- The order of the parameters of a constructor gives `component1`, the positions of the calls and the defaults.

## Decision

The order is strict.
An item keeps its place only when a move can change the behaviour.
The tools check the order, and the fix moves only what is safe.

### Names

| Case | Order |
|---|---|
| Two names | Alphabetical order, without case. The case decides only between two equal names. |
| Overloads | The text of the parameters decides, without case. |
| Test names in backticks | The text of the name. |

### File

| Place | Declarations | Order in the place |
|---|---|---|
| 1 | Properties | See [Properties](#properties). |
| 2 | `typealias` | Visibility, then name. |
| 3 | Functions | See [Functions](#functions). |
| 4 | Classes, each one followed by its extensions | See [Classes](#classes) and [Extensions](#extensions). |
| 5 | Extensions of the types that the file does not declare | See [Extensions](#extensions). |

A file can have more than one class.

### Classes

The visibility groups apply to all the classes of the file: public, `internal`, `protected`, then `private`.
In each group, the kinds come in this order:

1. `sealed interface`
2. `interface` and `fun interface`
3. `sealed class`
4. `abstract class`
5. `open class`
6. `enum class`
7. `annotation class`
8. `data class`
9. `value class`
10. `class` and `inner class`
11. `object` and `data object`

In each kind, the order is the name.
A `sealed` parent comes before its children.

### Class body

| Place | Declarations |
|---|---|
| 1 | The entries of an `enum`. They keep their order: it gives `ordinal` and `compareTo`. |
| 2 | `companion object`. Its body follows the same rules. |
| 3 | Secondary constructors, by the text of their parameters. Kotlin runs them after the properties, so their place does not matter. |
| 4 | Properties. See [Properties](#properties). |
| 5 | Functions. See [Functions](#functions). |
| 6 | Nested classes and objects. See [Classes](#classes). |
| 7 | Member extensions. See [Extensions](#extensions). |

The parameters of the primary constructor keep their order.

### Properties

| Place | Properties | Order in the place |
|---|---|---|
| 1 | `const` | Name. A `const` comes after the `const` that it reads: Kotlin needs this order. |
| 2 | `lateinit` | Name. |
| 3 | Properties with an initializer, and the `init` blocks | They keep their order, also when they are `private`. |
| 4 | Properties without an initializer: `abstract`, or with a getter only | `abstract`, public, `internal`, `protected`, then `private`. Then the name. |

A property with an initializer can read another property through a function.
This code compiles, but the value is `null` if the order changes.
The tool cannot see it, so these properties do not move.

### Functions

1. `abstract`, and a function of an interface without a body.
2. Public, with `open` and `override`.
3. `internal`.
4. `protected`.
5. `private`.

In each group, the order is the name.
The keywords `infix`, `inline`, `operator`, `suspend` and `tailrec` do not change the order.
The functions of a lifecycle (`onCreate`, `onStart`) and of a test (`setUp`, `tearDown`) also follow the name.

### Extensions

| Case | Place |
|---|---|
| The type is a class of the file, `Doc` or `Doc?` | Just after the class. |
| Another type, for example `List<Doc>` or `String` | At the end of the file, by the text of the type. |
| A member extension | At the end of the class. |

In each place, the `val` come before the `fun`.
Then the order is the name.
For one name, `Doc` comes before `Doc?`.

### Arguments

The named arguments of a call are in alphabetical order.
The positional arguments stay first, and a trailing lambda stays last.
The tool sorts a call only when no named value runs code: a literal, a name, a lambda or a reference.
When a value runs code, the tool reports nothing, because Kotlin runs the arguments in the order of the text.

### Infix functions

Do not declare an `infix` function.
A call of an `infix` function of a library stays possible, for example `shouldBe` or `to`.
When an `infix` function gets one more parameter, it cannot stay `infix`.
Then each call `a f b` must change to `a.f(b)`.

### Comments

The fix moves a declaration with its KDoc, its annotations and the comment lines just above it.
A comment apart from a declaration, like a section title, is not permitted.
The tool reports it and does not apply the fix.
A description of the file goes above the `package` line.

### Exceptions

A different order needs a `@Suppress` annotation with the id of the rule.
A comment on the line above gives the reason.
This exception is the same in each language.

```kotlin
// The steps run in the order of the list.
@Suppress("ktlint:hardening:declaration-order")
```

## Other options

| Option | Why we did not choose it |
|---|---|
| The official Kotlin conventions | They have no strict order. A reader must search for a declaration. |
| Sort all the properties | A property can read another one through a function. The code then fails at run time. |
| Sort the parameters of a constructor, and change each call | A ktlint fix sees one file, without the types. It cannot find the calls in the other files. |
| Named arguments in each call of a constructor | Kotlin does not permit named arguments for a Java class. Without the types, the tool cannot see a Java class. |
| One class in each file | Kotlin code often has more than one class in a file. |

## Consequences

- `hardening:declaration-order` checks the order of the file, of the classes, of the properties and of the extensions.
- `hardening:sorted-functions` checks the groups of functions.
- `hardening:sorted-arguments` reports nothing when a named value runs code.
- A new rule, `hardening:no-infix-declaration`, reports each `infix` function.
- The order of Dart comes later, from this decision.
