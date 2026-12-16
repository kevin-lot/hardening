---
id: no-nested-match
level: HARD_STYLE
languages: [rust]
paths: ["**/*.rs"]
check: [rust:order-check]
---

# No nested match

Do not end the arm of a `match` with a second `match`. Write a function for
the second one.

```rust
// Not good
match watcher {
    None => {}
    Some(watcher) => match watcher.unwatch(folder) {
        Err(error) => log_error(&error),
        Ok(()) => {}
    },
}

// Good
match watcher {
    None => {}
    Some(watcher) => unwatch(watcher, folder),
}

fn unwatch(watcher: &mut Watcher, folder: &Path) {
    match watcher.unwatch(folder) {
        Err(error) => log_error(&error),
        Ok(()) => {}
    }
}
```

## Reason

The reader follows one decision at a time. The name of the function tells what
the second decision is for.

## Fix

Choose the form that fits:

- Move the second `match` to a function.
- When the first `match` only finds a value, write one function with an early
  exit for each step: see [named-exit.md](named-exit.md). Then one flat `match`
  is left.

`order-check` reports each arm that ends with a `match`: alone, after a
`return`, or at the end of a block. It has no automatic fix, and it does not
read the macros. It does not report a `match` with one more statement after it
in the arm: write a function there too.

## Exceptions

None: the rule also applies to an arm that only does an action, and to the
tests.

A `match` that gives the value of a `let` in an arm is not at its end. It stays:
`let path = match find(id) { None => return, Some(path) => path };`.

## When in doubt

Ask the user when you do not find a clear name for the function.
