# Rust

1. A new version of the tool `rust` also changes `rust-version` in `Cargo.toml`: major and minor only.
2. Run `cargo update` for each `Cargo.lock` of the project (`--manifest-path` for a package out of the
   workspace). If a lock file changes, run the check. The message is
   `build(deps): update the dependencies to their compatible versions`.
3. Run `cargo update --dry-run --verbose` for each `Cargo.lock`. A line `Unchanged <crate> …
   (available: …)` whose crate is in a `Cargo.toml` of the project is a major update. Do them one at a
   time, the crates of one family together:
   - change the version in the `Cargo.toml`;
   - read the changes of the crate in its source, under `~/.cargo/registry`;
   - run the check until it passes;
   - commit with the message `build(deps): <crate> <version>`, and a body that tells what changed in
     the code.
