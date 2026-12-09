---
id: order-rust
level: HARD_STYLE
languages: [rust]
paths: ["**/*.rs"]
check: [rust:order-check]
---

# Rust order

The items of a Rust file have one strict order. The general rule is in
[order.md](order.md). `order-check` checks the order.

| Item | Order |
|---|---|
| Items of a file | `mod` and `use`, constants and statics, type aliases, types, functions, then the `tests` module. Each type is followed by its `impl` blocks: the inherent `impl` first. In each group, the public items come first. |
| Fields and variants | The fields of a struct, of a struct literal and of a pattern, and the variants of an enum, are in alphabetical order. A type with `#[derive(PartialOrd)]` or `#[derive(Ord)]` keeps its order: it is a business order. |
| Match arms | Alphabetical order, the integers by value. Arms that can overlap or that have a guard keep their order. A catch-all arm (`_`) is the last arm. |
| Arguments | The arguments of a function are in alphabetical order. `self` is the first argument. A leading `_` and `mut` do not count. |

## Reason

One order for all the code: the reader finds an item without a search. A
diff shows only real changes.

## Fix

`order-check` reports the items out of order. It has no automatic fix: a
move of fields, variants, arms or arguments can change the behaviour. Move
the items by hand. `mise run hardening:check` runs it.

When you move the arguments of a function, change each call too. The
compiler does not see two swapped arguments of the same type.

## Exceptions

A different order needs one of the reasons of [order.md](order.md). These
cases keep their order, and `order-check` accepts them:

- An external trait sets the order of the arguments of its methods.
- A `macro_rules!` comes before its first use.
- `#[derive(PartialOrd, Ord)]` compares in the order of the variants or
  fields. Use it only for a business order (reason 3 of
  [order.md](order.md)).

## When in doubt

Ask the user when you do not know if the program uses a business order.
