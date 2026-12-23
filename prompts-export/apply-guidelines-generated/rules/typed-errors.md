---
id: typed-errors
level: HARD_STYLE
languages: [dart, rust]
paths: ["Cargo.toml", "**/*.dart", "**/*.rs"]
---

# Typed errors

A function that can fail returns a `Result`: the value, or a failure with a type
of the project. The failure is never a text, and never a general type that the
language or a library gives.

| Language | Type of the result | Type of a failure |
|---|---|---|
| Dart | `Result<T, F>` of the project | a `sealed class` that implements `Failure` |
| Rust | `Result<T, E>` | an `enum` with `thiserror` |

- Write one failure type for each group of failures that a caller handles
  together, with one case for each failure. One type for each module is usual.
- Name the case after the operation that failed, not after the type of the cause:
  `Read`, not `Io`.
- Read each result: a `switch` or a `match` that names each case, or return it to
  the caller.

## Dart

The project declares these types one time, in a package that all its code uses:

```dart
abstract interface class Failure {
  /// For the logs, not for the user.
  String get message;
}

sealed class Result<T, F extends Failure> {
  const Result();
}

final class Err<T, F extends Failure> extends Result<T, F> {
  const Err(this.failure);

  final F failure;
}

final class Ok<T, F extends Failure> extends Result<T, F> {
  const Ok(this.value);

  final T value;
}
```

A function that more than one module needs goes in `Result`, for example `map`.
Do not write a function that drops the failure, for example `valueOrNull`.

Each module declares its failures:

```dart
// Not good
Future<Feed> loadFeed(Uri url) async {
  …
  if (status == 404) throw Exception('No feed at $url');
}

// Good
sealed class FeedFailure implements Failure {}

final class FeedNotFound extends FeedFailure {
  FeedNotFound(this.url);

  final Uri url;

  @override
  String get message => 'No feed at $url';
}

Future<Result<Feed, FeedFailure>> loadFeed(Uri url) async {
  …
  if (status == 404) return Err(FeedNotFound(url));
}

return switch (await loadFeed(url)) {
  Err(failure: FeedNotFound()) => showMissing(),
  Ok(:final value) => show(value),
};
```

- Throw only an `Error` of Dart, for a bug: `ArgumentError`, `StateError`. Do not
  catch it.
- A library throws its exceptions. Catch each one by its type, next to the call,
  and return a `Failure`. Do not write `on Exception`, `on Object`, or a `catch`
  without a type: they hide the bugs. The same is true for `catchError` and
  `handleError` without `test`, `onError<Object>`, and `then` with `onError`.
- The word `Error` stays for a bug. Name an expected failure `…Failure`.
- The text for the user is not in the failure. The screen chooses it in a
  `switch`.

## Rust

The error of a `Result` is never a `String`, a `&str`, a `Box<dyn Error>` or an
`anyhow::Error`: in a return type, in a field, or in a message between threads.

- Write `#[from]` only for an error type of the project. For the other types,
  such as `io::Error`, write `.map_err(…)` with the variant.
- Put the message of the cause in the message of the variant. Show the error
  with `{error}`, not with its chain of sources.

```rust
/// Why the settings cannot load.
#[derive(Debug, thiserror::Error)]
enum SettingsError {
    #[error(transparent)]
    Config(#[from] ConfigError),
    #[error("cannot read {}: {source}", .path.display())]
    Read { path: PathBuf, source: io::Error },
}

let text = fs::read_to_string(path)
    .map_err(|source| return SettingsError::Read { path: path.to_owned(), source })
    .or_error()?;
```

## Reason

The failure is in the type of the function. Thus the caller cannot get the value
without the case of the failure, and the compiler checks it. With a new failure,
each `switch` or `match` that names the cases does not compile until it handles
this failure. An exception goes through all the callers, and no signature tells
it.

A caller can handle one failure and not the others, and a test can check the
exact failure. A text gives only a text.

In Rust, `#[from]` on an `io::Error` hides the operation that failed: the line
with `.map_err(…)` tells it. With the cause in the message and in the chain, the
user would read it two times.

## Fix

Change the type of the function, then follow the errors of the compiler.

- Dart: look for `throw`, `Future.error`, `completeError`, `on Exception` and
  `on Object`.
- Rust: look for `, String>`, `str>`, `Box<dyn`, `anyhow` and `.context(`.

Read the errors that the library can return before you write the message: one
type can also cover a closed connection or a timeout.

Some libraries do not show the cause of their error in its message. Then add
this cause to the message of the variant: in Rust, `{error}` alone loses it.

## Exceptions

- An interface that asks for a different type or for an exception, such as
  `zed_extension_api::Result` and its `String`.
- The tests and their helpers can throw what a library throws, and can use a
  general error in Rust. They read each `Result` too.
- A library crate of Rust can have one general variant with `#[from]` for the
  errors of a dependency, such as `StateError::Sqlite`. Its caller adds the
  operation.

For another case, write the reason in a comment above the function. In Dart, the
`ignore` comment has the name of the rule: `hardening/catch_only_exception`,
`hardening/no_ignored_result` or `hardening/throw_only_error`.

## When in doubt

Ask the user when you do not know which failures a caller handles together.
