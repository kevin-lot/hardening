//! Reports the Rust code that is not as the rules ask.

use std::process::ExitCode;

use hardening::check_rust_rules;

fn main() -> ExitCode {
    return check_rust_rules();
}
