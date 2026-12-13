---
id: named-exit
level: HARD_STYLE
languages: [rust]
paths: ["Cargo.toml", "**/*.rs"]
check: [hardening:check-code, rust:order-check]
---

# Named exit

Write the name of what leaves the function before each `?`: `.or_error()` on a
`Result`, `.or_none()` on an `Option`. Do not write a `?` alone.

```rust
let config = Config::load(path).or_error()?;
let parent = path.parent().or_none()?;
```

Do not write a `match` that only returns the error or `None`. Keep the `match`
when a case does something different: then it tells that the function handles
this case.

## Reason

The reader of a diff sees one line, not the signature of the function that it
calls. A `?` alone does not tell if an error or a `None` leaves the function.

## Fix

The two methods are not in the standard library. Add these traits to the
project: in a small crate for a workspace, or in a module. In a module, write
`pub(crate) trait`.

```rust
/// Names an exit with an error.
pub trait OrError: Sized {
    /// Gives the `Result` unchanged: the `?` after it returns the error from the function.
    #[must_use]
    fn or_error(self) -> Self;
}

/// Names an exit with `None`.
pub trait OrNone: Sized {
    /// Gives the `Option` unchanged: the `?` after it returns `None` from the function.
    #[must_use]
    fn or_none(self) -> Self;
}

impl<T> OrNone for Option<T> {
    fn or_none(self) -> Self {
        return self;
    }
}

impl<T, E> OrError for Result<T, E> {
    fn or_error(self) -> Self {
        return self;
    }
}
```

Implement each trait for one type only: then a wrong name does not compile.

`order-check` reports each `?` without its name, in the macros too. It does not
report a `match` that only returns the error or `None`: look for it.

`hardening:check-code` reports two clippy lints that go against the rule. Set
them in `Cargo.toml`, in `[workspace.lints.clippy]` or `[lints.clippy]`:

- `question_mark = "allow"`. It is on by default, and asks for a `?` alone.
- `question_mark_used = "allow"`, when the group `restriction` is on. It
  refuses each `?`.

## Exceptions

A build script (`build.rs`) that cannot use the traits writes a `match`.

A `?` that does not leave the function is not an exit: `debug!(?value)`,
`T: ?Sized`, and the `$(…)?` of a `macro_rules!`.

No comment turns the rule off: `// order-check: keep` is only for the order.

## When in doubt

Ask the user when the two names do not tell what leaves the function, for
example with a type that is not a `Result` or an `Option`.
