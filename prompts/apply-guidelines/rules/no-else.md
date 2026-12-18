---
id: no-else
level: HARD_STYLE
languages: [all]
paths: ["**/*"]
check: [dart:hardening/no_else, kotlin:hardening/no_else, hardening:check-code, rust:order-check]
---

# No else

Do not write `else` after an `if` statement. Leave early in the `if`
branch, then write the main path. Use guard clauses and early returns.

When the code continues after the two cases, or when the cases give a value,
Rust uses a function with the same early returns:

```rust
// Not good
let node = if is_merge { 'M' } else { '*' };

// Good
let node = node_symbol(is_merge);

const fn node_symbol(is_merge: bool) -> char {
    if is_merge {
        return 'M';
    }
    return '*';
}
```

An `else if` becomes one more `if` with its `return`. Do not write a Rust
`match` on a `bool`: the early return is the only form. The clippy lint
`match_bool` of the group `pedantic` refuses it.

In Rust, do not write `let … else`. Write a `match` that names each case:
`None => return false`, then `Some(x) => x`. To return only `None` or the
error, see [named-exit.md](named-exit.md). The clippy lint `manual_let_else`
asks for `let … else`, so the project allows it.

## Reason

The main path stays at the left margin. The reader sees the special cases
first, and each case ends where it starts.

## Fix

Put `return`, `continue` or `break` at the end of the `if` branch. Then move
the `else` branch after the `if`. In Dart, the fix of the plugin does this
when the `if` branch already leaves.

In Rust, `order-check` reports each `else` of an `if` and each `let … else`,
in the macros too. It has no automatic fix. It does not report the `else` of
`if $a $b else $c` in a `macro_rules!`: look for it.

In place of `cfg_if!`, write `cfg_select!` of the standard library: it has no
`else`.

`hardening:check-code` reports two clippy lints that go against the rule. Set
them in `Cargo.toml`, in `[workspace.lints.clippy]` or `[lints.clippy]`:

- `manual_let_else = "allow"`. It asks for `let … else`.
- `needless_return = "allow"`. It is on by default, and refuses the `return` at
  the end of a function.

## Exceptions

In Kotlin and in Dart, an `if` that gives a value keeps its `else`. For
example, a Kotlin `if` expression or a Dart `if` in a collection. Rust has no
exception.

An `else =>` in a Rust macro is an arm of the macro, not the `else` of an `if`.
For example, in `tokio::select!`.

## When in doubt

Ask the user when a guard clause makes the code less clear. Longer code
is not a reason to keep the `else`.
