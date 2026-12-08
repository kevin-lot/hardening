# Hardening for Rust

Hardening for Rust is `order-check`, a small tool on `syn`. It reads the Rust
files and reports the code that is out of order, and each `let … else`. It
does not change the code.

## Rules

| Rule | What it checks |
|---|---|
| Items | The groups of a file: `mod` and `use`, constants and statics, type aliases, types, functions, then the `tests` module. Each type is followed by its `impl` blocks. In each group, the public items come first. |
| Fields and variants | The fields of a struct, of a struct literal and of a pattern, and the variants of an enum, are in alphabetical order. A type with `#[derive(PartialOrd)]` or `#[derive(Ord)]` keeps its order: it is a business order. |
| Match arms | The arms are in alphabetical order, the integers by value. Arms that can overlap or that have a guard keep their order. A catch-all arm (`_`) is the last arm. |
| Arguments | The arguments of a function are in alphabetical order. `self` is the first argument. A leading `_` and `mut` do not count. |
| No `let … else` | A `let … else` is reported: a `match` names each case (`skills/hardening/rules/no-else.md`). |

## Use it

In a project with a `Cargo.toml` at the root, `mise run hardening:check`
runs the tool on the Rust files of git. It skips the generated files. To run
it alone:

```bash
cargo run --locked --quiet -- [FILE…]
```

Without a file, the tool reads the `*.rs` files under `crates/`. It writes
each finding as `file:line: message`, and it stops with an error when it
finds one.

## Develop it

```bash
cargo test --locked
```

The tests are in `src/tests.rs`. `mise run check` also runs the tool on its
own code.
