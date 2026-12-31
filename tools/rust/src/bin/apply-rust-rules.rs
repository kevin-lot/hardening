//! Corrects the Rust code with the rules, where it can.

use std::process::ExitCode;

use hardening::apply_rust_rules;

fn main() -> ExitCode {
    return apply_rust_rules();
}
