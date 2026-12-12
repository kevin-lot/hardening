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
| Fields of a struct or of a variant | Alphabetical order, except for the types of [Exceptions](#exceptions). |
| Variants of an enum | Alphabetical order, except for the types of [Exceptions](#exceptions) and an enum with a value `A = 1`. |
| Fields of a struct literal | Alphabetical order, only when no value runs code: a literal, a name, a closure or a reference. Rust runs the values in the order of the text. |
| Fields of a pattern | Alphabetical order. |
| Match arms | Alphabetical order, the integers by value. Arms that can overlap or that have a guard keep their order. A catch-all arm (`_`) is the last arm. |
| Arguments of a function | They keep their order: each call gives them by position. |

## Reason

One order for all the code: the reader finds an item without a search. A
diff shows only real changes.

## Fix

`order-check` reports the items out of order. It has no automatic fix: a
move of fields, variants or arms can change the behaviour. Move the items
by hand. `mise run hardening:check-code` runs it.

## Exceptions

A different order needs one of the reasons of [order.md](order.md).
`order-check` keeps the order of the fields and of the variants of a type
with one of these attributes:

- `#[repr(…)]`: the order gives the layout in memory.
- `#[derive(PartialOrd)]` or `#[derive(Ord)]`: the comparison uses the
  order. Use it only for a business order (reason 3 of
  [order.md](order.md)).
- `#[derive(Serialize)]` or `#[derive(Deserialize)]`: a binary format reads
  the fields by position (reason 2 of [order.md](order.md)).

A `#[cfg_attr(…)]` that gives one of them counts too.

For another case, for example the order of `drop`, write
`// order-check: keep` just above the type, the `match` or the struct
literal. Write the reason on the line above it. `mise run hardening:check-code`
fails when the reason is missing.

```rust
// The guard drops before the data.
// order-check: keep
struct Locked {
    guard: Guard,
    data: Data,
}
```

A `macro_rules!` comes before its first use: `order-check` accepts it.

## When in doubt

Ask the user when you do not know if the program uses a business order.
