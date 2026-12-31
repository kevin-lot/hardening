use std::env;
use std::fs;
use std::io::ErrorKind;
use std::process;

use super::ActiveRules;
use super::ELSE;
use super::GENERAL_ERROR;
use super::LET_ELSE;
use super::LINT_OFF;
use super::LIST_OF_IMPORTS;
use super::LONG_CLOSURE;
use super::NESTED_MATCH;
use super::NONE_STAYS_NONE;
use super::TUPLE;
use super::UNTYPED_IDENTIFIER;
use super::check_file;
use super::check_source;
use super::fix::FixError;
use super::fix::fix_source;
use super::rust_files;

/// A code before and after the fix.
struct Fix {
    after: &'static str,
    before: &'static str,
}

/// A place of order-rust.md, with a code for it, where `N` is the name.
struct Place {
    code: &'static str,
    name: &'static str,
}

/// A code with a wide comment, before and after the fix.
struct Wide {
    after: String,
    before: String,
}

#[test]
fn a_catch_all_arm_stays_last() {
    let source = "fn f(x: u8) { match x { 2 => (), 10 => (), _ => () } }";
    assert_eq!(findings(source), Vec::<String>::new());
}

#[test]
fn a_comment_of_two_lines_is_accepted() {
    for source in [
        "// One.\n// Two.\nfn f() {}",
        "/// One.\n/// Two.\n// Why.\nfn f() {}",
        "/// One.\n/// ```\n/// a();\n/// b();\n/// ```\nfn f() {}",
        "/// One.\n/// Two.\n///\n/// # Errors\n///\n/// Three.\n/// Four.\nfn f() {}",
        "// Why.\n// hardening: keep\n// hardening-rule: order\nfn f() {}",
        "// One.\n// Two.\n\n// Three.\nfn f() {}",
        "/*\n One.\n Two.\n*/\nfn f() {}",
        "const A: &str = \"\n// 1\n// 2\n// 3\n\";",
        "fn f() {\n    a(); // One.\n    b(); // Two.\n    c(); // Three.\n}",
    ] {
        assert_eq!(
            findings(source),
            Vec::<String>::new(),
            "{source}"
        );
    }
}

#[test]
fn a_comment_over_the_width_is_accepted_with_a_code_or_a_link() {
    let long = "a".repeat(120);
    for source in [
        format!("// See https://{long} now.\nfn f() {{}}\n"),
        format!(
            "// See https://{} now.\nfn f() {{}}\n",
            "a".repeat(110)
        ),
        format!(
            "/// See https://{} now.\nfn f() {{}}\n",
            "a".repeat(109)
        ),
        format!("/// One.\n/// ```\n/// let a = {long};\n/// ```\nfn f() {{}}\n"),
        format!(
            "// hardening: keep {}\nfn f() {{}}\n",
            "why ".repeat(40)
        ),
        format!("// {}\nfn f() {{}}\n", "é".repeat(117)),
    ] {
        assert_eq!(
            findings(&source),
            Vec::<String>::new(),
            "{source}"
        );
        assert_eq!(fixed(&source), source);
    }
}

#[test]
fn a_file_that_cannot_be_read_is_reported() {
    let file = env::temp_dir().join(format!(
        "hardening-none-{}.rs",
        process::id()
    ));
    let name = file.display().to_string();
    let found = check_file(&name, &ActiveRules::All);
    assert_eq!(found.len(), 1);
    assert!(
        found[0].starts_with(&format!("{name}: cannot read: ")),
        "{found:?}"
    );
}

#[test]
fn a_folder_that_cannot_be_read_is_an_error() {
    let dir = env::temp_dir().join(format!(
        "hardening-no-folder-{}",
        process::id()
    ));
    let error = rust_files(&dir).unwrap_err();
    assert_eq!(error.dir, dir);
    assert_eq!(error.source.kind(), ErrorKind::NotFound);
    assert!(
        error.to_string().starts_with(&format!(
            "cannot read {}: ",
            dir.display()
        )),
        "{error}"
    );
}

#[test]
fn a_general_error_is_reported() {
    for ty in [
        "Result<u8, String>",
        "Result<u8, &'static str>",
        "Result<(), Box<dyn std::error::Error + Send>>",
        "Result<u8, Cow<'static, str>>",
        "io::Result<Result<u8, anyhow::Error>>",
        "anyhow::Result<u8>",
    ] {
        let source = format!("fn f() -> {ty} {{}}");
        assert_eq!(
            findings(&source),
            [format!("t.rs:1: {GENERAL_ERROR}")],
            "{source}"
        );
    }
}

#[test]
fn a_general_error_outside_the_tests_is_reported() {
    for predicate in [
        "not(test)",
        "any(test, unix)",
        "all(unix, not(test))",
    ] {
        let source = format!("#[cfg({predicate})]\nfn f() -> Result<u8, String> {{}}");
        assert_eq!(
            findings(&source),
            [format!("t.rs:2: {GENERAL_ERROR}")],
            "{source}"
        );
    }
}

#[test]
fn a_general_error_that_has_a_name_is_reported() {
    for source in [
        "use anyhow::Result;",
        "use anyhow::Context as _; use anyhow::Error as AnyError;",
        "use anyhow::*;",
        "impl FromStr for S { type Err = String; }",
        "impl TryFrom<u8> for S { type Error = Box<dyn Error>; }",
    ] {
        assert_eq!(
            findings(source),
            [format!("t.rs:1: {GENERAL_ERROR}")],
            "{source}"
        );
    }
}

#[test]
fn a_general_identifier_is_reported() {
    for source in [
        "fn f(feed_id: u64) {}",
        "fn f(id: Option<&str>) {}",
        "fn feed_id() -> Box<str> {}",
        "struct S {\n    id: String,\n}",
        "const FEED_ID: &str = \"\";",
        "static FEED_ID: u8 = 1;",
        "trait T {\n    fn f(id: PathBuf);\n}",
        "trait T {\n    const FEED_ID: u8;\n}",
        "impl S {\n    const ID: u8 = 1;\n}",
    ] {
        let line = source.lines().count().div_ceil(2);
        assert_eq!(
            findings(source),
            [format!(
                "t.rs:{line}: {UNTYPED_IDENTIFIER}"
            )],
            "{source}"
        );
    }
}

#[test]
fn a_list_of_imports_is_reported() {
    for source in [
        "use a::{b, c};",
        "use a::{b};",
        "use {a, b};",
        "use a::{self, b};",
        "use a::{self};",
        "use a::b::{c::{d, e}};",
        "pub use a::{\n    // Why.\n    b,\n    c,\n};",
        "fn f() { use a::{b, c}; }",
    ] {
        assert_eq!(
            findings(source),
            [format!("t.rs:1: {LIST_OF_IMPORTS}")],
            "{source}"
        );
    }
}

#[test]
fn a_long_comment_is_reported() {
    for source in [
        "fn a() {}\n// One.\n// Two.\n// Three.\nfn f() {}",
        "fn a() {}\n/// One.\n///\n/// Three.\nfn f() {}",
        "fn a() {}\n/// One.\n///\n/// # Errors\n///\n/// 1\n/// 2\n/// 3\nfn f() {}",
        "fn a() {}\n/* One.\n Two.\n Three. */\nfn f() {}",
        "fn a() {}\n/** One.\n Two.\n Three. */\nfn f() {}",
    ] {
        assert_eq!(
            findings(source),
            ["t.rs:2: comment of 3 lines: write 2 at most, that tell why"],
            "{source}"
        );
    }
}

#[test]
fn a_match_before_the_end_of_an_arm_is_accepted() {
    let source = "fn f(x: A) {\n    match x {\n        A(n) => {\n            let m = match n {\n                None => return,\n                Some(m) => m,\n            };\n            g(m);\n        }\n        _ => {}\n    }\n}";
    assert_eq!(findings(source), Vec::<String>::new());
}

#[test]
fn a_match_in_an_arm_is_reported() {
    let action = "fn f(x: A) {\n    match x {\n        A(n) => match n {\n            Err(e) => g(e),\n            Ok(()) => {}\n        },\n        _ => {}\n    }\n}";
    assert_eq!(
        findings(action),
        [format!("t.rs:3: {NESTED_MATCH}")]
    );
    let returned = "fn f(x: A) -> u8 {\n    match x {\n        A(n) => return match n {\n            0 => 1,\n            _ => 2,\n        },\n        _ => return 3,\n    }\n}";
    assert_eq!(
        findings(returned),
        [format!("t.rs:3: {NESTED_MATCH}")]
    );
    let after_a_let = "fn f(x: A) {\n    match x {\n        A(n) => {\n            let m = g(n);\n            match m {\n                0 => h(),\n                _ => {}\n            }\n        }\n        _ => {}\n    }\n}";
    assert_eq!(
        findings(after_a_let),
        [format!("t.rs:3: {NESTED_MATCH}")]
    );
}

#[test]
fn a_typed_error_is_accepted() {
    for source in [
        "fn f() -> Result<String, FeedError> {}",
        "fn f() -> io::Result<String> {}",
        "// The plugin API.\n// hardening: keep\nfn f() -> Result<u8, String> {}",
        "impl T for S {\n    fn f() -> Result<u8, String> {}\n}",
        "#[cfg(test)]\nmod tests {\n    fn f() -> Result<u8, String> {}\n}",
        "#[cfg(test)]\nmod fixtures {\n    fn f() -> Result<u8, String> {}\n}",
        "#[cfg(all(test, feature = \"notify\"))]\nfn f() -> Result<u8, String> {}",
        "#[cfg(all(test, not(windows)))]\nmod b {\n    fn f() -> Result<u8, String> {}\n}",
        "#[cfg(test)]\nimpl S {\n    fn f() -> Result<u8, String> {}\n}",
        "#[cfg(test)]\nstruct S {\n    result: Result<u8, String>,\n}",
        "#[cfg(test)]\nuse anyhow::Result;",
        "trait T {\n    #[cfg(test)]\n    fn f() -> Result<u8, String>;\n}",
        "use anyhow::Context as _;",
        "impl FromStr for S {\n    type Err = FeedError;\n}",
        "impl Iterator for S {\n    type Item = String;\n}",
        "#[tokio::test]\nasync fn f() -> Result<(), Box<dyn Error>> {}",
        "impl S {\n    #[cfg(test)]\n    fn f() -> Result<u8, String> {}\n}",
    ] {
        assert_eq!(
            findings(source),
            Vec::<String>::new(),
            "{source}"
        );
    }
    let in_a_test = "fn f() -> Result<u8, String> {}";
    for file in ["crates/a/tests/b.rs", "src/tests.rs"] {
        assert_eq!(
            check_source(file, in_a_test, &ActiveRules::All),
            Vec::<String>::new()
        );
    }
}

#[test]
fn a_typed_identifier_is_accepted() {
    for source in [
        "fn f(feed_id: FeedId, grid: u8, valid: bool) {}",
        "struct FeedId(u64);",
        "// The format of the server.\n// hardening: keep\nfn f(feed_id: u64) {}",
        "impl T for S {\n    const ID: u8 = 1;\n    fn f(id: u8) {}\n}",
        "extern \"C\" {\n    fn f(id: u8);\n}",
        "fn f() {\n    let id: u8 = 1;\n    g(id);\n}",
    ] {
        assert_eq!(
            findings(source),
            Vec::<String>::new(),
            "{source}"
        );
    }
}

#[test]
fn an_alias_of_a_function_type_is_accepted() {
    for ty in [
        "fn(u8) -> u8",
        "&'a mut dyn FnMut(&[u8]) -> u8",
        "&'a mut (dyn FnMut(&[u8]) -> u8 + Send)",
        "Box<dyn FnOnce()>",
        "std::sync::Arc<dyn Fn() -> u8 + Send + Sync + 'static>",
        "Rc<dyn Fn()>",
    ] {
        let source = format!("type A<'a> = {ty};");
        assert_eq!(
            findings(&source),
            Vec::<String>::new(),
            "{source}"
        );
    }
    let associated = "trait T {\n    type A;\n}\nimpl T for S {\n    type A = u8;\n}";
    assert_eq!(
        findings(associated),
        Vec::<String>::new()
    );
}

#[test]
fn an_alias_of_another_type_is_reported() {
    for ty in [
        "u64",
        "Vec<fn()>",
        "result::Result<T, E>",
        "Arc<Mutex<u8>>",
        "Box<dyn Display>",
        "Other",
    ] {
        let source = format!("type A<T> = {ty};");
        assert_eq!(
            findings(&source),
            ["t.rs:1: `type` without a function type: write a `struct`, or the type itself"],
            "{source}"
        );
    }
    let in_a_function = "fn f() {\n    type A = u8;\n}";
    assert_eq!(findings(in_a_function).len(), 1);
}

#[test]
fn an_impl_comes_right_after_its_type() {
    let sorted = "struct A; impl A {} impl std::fmt::Display for A {} struct B; impl B {}";
    assert_eq!(findings(sorted), Vec::<String>::new());
    let unsorted = "struct A; struct B; impl B {} impl A {}";
    assert_eq!(
        findings(unsorted),
        ["t.rs:1: `B` (line 1) is out of order: `impl A` (line 1) comes here"]
    );
}

#[test]
fn an_import_of_one_name_is_accepted() {
    for source in [
        "use a::b;\nuse a::c;",
        "use a::*;",
        "use a::b as _;",
        "use std::io;",
        "// The table of the server.\n#[rustfmt::skip]\nuse a::{b, c};",
        "// The table of the server.\n// hardening: keep\nuse a::{b, c};",
    ] {
        assert_eq!(
            findings(source),
            Vec::<String>::new(),
            "{source}"
        );
    }
}

#[test]
fn and_then_takes_a_short_closure() {
    let short = "fn f(x: Option<u8>) -> Option<u8> {\n    return x.and_then(|n| return g(n)).and_then(h);\n}";
    assert_eq!(findings(short), Vec::<String>::new());
    let statements = "fn f(x: Option<u8>) -> Option<u8> {\n    return x.and_then(|n| {\n        let m = g(n);\n        return h(m);\n    });\n}";
    assert_eq!(
        findings(statements),
        [format!("t.rs:2: {LONG_CLOSURE}")]
    );
    let with_match = "fn f(x: Option<u8>) -> Option<u8> {\n    return x.and_then(|n| match n {\n        0 => return None,\n        _ => return g(n),\n    });\n}";
    assert_eq!(
        findings(with_match),
        [format!("t.rs:2: {LONG_CLOSURE}")]
    );
}

#[test]
fn arguments_keep_their_order() {
    // Each call gives them by position: a move would need a change of each call.
    let source = "trait T {\n    fn g(&self, b: u8, a: u8);\n}\nfn f(b: u8, a: u8) {}";
    assert_eq!(findings(source), Vec::<String>::new());
}

#[test]
fn arms_that_can_overlap_keep_their_order() {
    let guarded = "fn f(x: Option<u8>) { match x { Some(n) if n > 1 => (), None => (), Some(_) => () } }";
    assert_eq!(findings(guarded), Vec::<String>::new());
    let same_head = "fn f(x: Option<Option<u8>>) { match x { Some(None) => (), Some(Some(_)) => (), None => () } }";
    assert_eq!(
        findings(same_head),
        Vec::<String>::new()
    );
}

/// Checks that `section` of order-rust.md gives the order of the checker. `codes` gives the code of
/// each place, where `N` is the name.
fn assert_section(
    section: &str,
    codes: &[Place],
    wrap: fn(&str) -> String,
) {
    let places = places(section);
    let names: Vec<&str> = codes.iter().map(|place| return place.name).collect();
    assert_eq!(places, names, "{section}");
    let items: Vec<String> = codes
        .iter()
        // The names go down: only the place can give the order.
        .zip(('A'..='Z').rev())
        .map(|(place, name)| return place.code.replace('N', &name.to_string()))
        .collect();
    for [first, second] in items.array_windows() {
        let sorted = wrap(&format!("{first}\n{second}"));
        assert_eq!(
            findings(&sorted),
            Vec::<String>::new(),
            "{sorted}"
        );
        let unsorted = wrap(&format!("{second}\n{first}"));
        assert_eq!(
            findings(&unsorted).len(),
            1,
            "{unsorted}"
        );
    }
}

#[test]
fn derived_comparisons_keep_the_business_order() {
    let variants = "#[derive(PartialEq, PartialOrd)]\nenum Rank { Jack, Queen, King }";
    assert_eq!(findings(variants), Vec::<String>::new());
    let fields = "#[derive(Eq, Ord, PartialEq, PartialOrd)]\nstruct Version { major: u8, minor: u8 }";
    assert_eq!(findings(fields), Vec::<String>::new());
}

#[test]
fn each_marker_has_its_rule() {
    let library = include_str!("lib.rs");
    let markers = library
        .lines()
        .chain(include_str!("comments.rs").lines())
        .chain(include_str!("fix_comments.rs").lines())
        .filter_map(|line| return line.trim_start().strip_prefix("// hardening-rule: "));
    for marker in markers {
        assert!(
            library.contains(&format!("=> return \"{marker}\",")),
            "{marker}"
        );
    }
}

#[test]
fn early_returns_are_accepted() {
    let source = "fn f(a: bool) -> u8 {\n    if a {\n        return 1;\n    }\n    return 2;\n}";
    assert_eq!(findings(source), Vec::<String>::new());
}

#[test]
fn else_in_a_macro_is_reported() {
    let source = "fn f(a: bool) {\n    g!(if a {\n        1\n    } else {\n        2\n    });\n}";
    assert_eq!(
        findings(source),
        [format!("t.rs:4: {ELSE}")]
    );
    let with_let = "fn f(x: Option<u8>) {\n    g! {\n        let Some(n) = x else { return; };\n    }\n}";
    assert_eq!(
        findings(with_let),
        [format!("t.rs:3: {LET_ELSE}")]
    );
    // This `else` is an arm of the macro.
    let arm = "fn f() {\n    select! { x = g() => { h(x) } else => {} }\n}";
    assert_eq!(findings(arm), Vec::<String>::new());
}

#[test]
fn else_is_reported() {
    let statement = "fn f(a: bool) {\n    if a {\n        g();\n    } else {\n        h();\n    }\n}";
    assert_eq!(
        findings(statement),
        [format!("t.rs:4: {ELSE}")]
    );
    let value = "fn f(a: bool) {\n    let n = if a { 1 } else { 2 };\n}";
    assert_eq!(
        findings(value),
        [format!("t.rs:2: {ELSE}")]
    );
    let chain = "fn f(a: bool, b: bool) {\n    let n = if a {\n        1\n    } else if b {\n        2\n    } else {\n        3\n    };\n}";
    assert_eq!(
        findings(chain),
        [
            format!("t.rs:4: {ELSE}"),
            format!("t.rs:6: {ELSE}")
        ]
    );
}

#[test]
fn exits_with_a_name_are_accepted() {
    let error = "fn f() -> Result<u8, E> {\n    let n = g().await.or_error()?;\n    return Ok(n);\n}";
    assert_eq!(findings(error), Vec::<String>::new());
    let none = "fn f(x: Option<A>) -> Option<u8> {\n    return x.or_none()?.b().or_none()?.c;\n}";
    assert_eq!(findings(none), Vec::<String>::new());
    let in_macro = "fn f() -> Result<(), E> {\n    println!(\"{}\", g().or_error()?);\n    return Ok(());\n}";
    assert_eq!(findings(in_macro), Vec::<String>::new());
}

#[test]
fn exits_without_a_name_are_reported() {
    let alone = "fn f() -> Result<u8, E> {\n    let n = g()?;\n    return Ok(n);\n}";
    assert_eq!(
        findings(alone),
        ["t.rs:2: `?`: write `.or_error()?` or `.or_none()?`"]
    );
    let on_its_line = "fn f() -> Option<u8> {\n    let n = g()\n        .h()\n        ?;\n    return Some(n);\n}";
    assert_eq!(
        findings(on_its_line),
        ["t.rs:4: `?`: write `.or_error()?` or `.or_none()?`"]
    );
    // The name is the last call, without arguments.
    let other_call = "fn f() -> Result<u8, E> {\n    return Ok(g().or_error().h()?);\n}";
    assert_eq!(findings(other_call).len(), 1);
    let with_argument = "fn f() -> Result<u8, E> {\n    return Ok(g().or_error(1)?);\n}";
    assert_eq!(findings(with_argument).len(), 1);
    let twice = "fn f() -> Result<u8, E> {\n    return Ok(g().or_error()??);\n}";
    assert_eq!(findings(twice).len(), 1);
}

#[test]
fn exits_without_a_name_are_reported_in_a_macro() {
    for value in [
        "g()",
        "x",
        "x.0",
        "v[0]",
        "g().or_error(1)",
        "or_error()",
        "g().or_error()?",
    ] {
        let source = format!("fn f() -> Result<(), E> {{\n    println!(\"{{}}\", {value}?);\n    return Ok(());\n}}");
        assert_eq!(
            findings(&source),
            ["t.rs:2: `?`: write `.or_error()?` or `.or_none()?`"],
            "{value}"
        );
    }
}

#[test]
fn explicit_discriminants_keep_the_order_of_variants() {
    let source = "enum Code { Ok = 0, Error = 1 }";
    assert_eq!(findings(source), Vec::<String>::new());
}

/// The findings in `source`, as the file `t.rs`.
fn findings(source: &str) -> Vec<String> {
    return check_source("t.rs", source, &ActiveRules::All);
}

fn fixed(source: &str) -> String {
    return fix_source(source, &ActiveRules::All).unwrap();
}

#[test]
fn groups_come_in_order() {
    let sorted = "use std::fmt;\ntype B = fn();\nconst A: u8 = 1;\nstruct C;\nfn d() {}\n\
                  #[cfg(test)]\nmod tests {}";
    assert_eq!(findings(sorted), Vec::<String>::new());
    let unsorted = "fn d() {}\nstruct C;";
    assert_eq!(
        findings(unsorted),
        ["t.rs:1: `d` (line 1) is out of order: `C` (line 2) comes here"]
    );
}

#[test]
fn if_let_is_reported() {
    let message = "`if let`: write a `match` that names each case";
    let with_match = "fn f(x: Option<u8>) {\n    match x {\n        None => {}\n        Some(n) => g(n),\n    }\n}";
    assert_eq!(
        findings(with_match),
        Vec::<String>::new()
    );
    let with_if = "fn f(x: Option<u8>) {\n    if let Some(n) = x {\n        g(n);\n    }\n}";
    assert_eq!(
        findings(with_if),
        [format!("t.rs:2: {message}")]
    );
    let chain = "fn f(x: Option<u8>) {\n    if a\n        && let Some(n) = x\n    {\n        g(n);\n    }\n}";
    assert_eq!(
        findings(chain),
        [format!("t.rs:3: {message}")]
    );
    let guard =
        "fn f(x: Option<u8>) {\n    match y {\n        _ if let Some(n) = x => g(n),\n        _ => {}\n    }\n}";
    assert_eq!(
        findings(guard),
        [format!("t.rs:3: {message}")]
    );
}

#[test]
fn if_let_is_reported_in_a_closure_of_a_while() {
    let source = "fn f() {\n    while v.iter().any(|x| {\n        if let Some(n) = x {\n            g(n);\n        }\n        true\n    }) {}\n}";
    assert_eq!(
        findings(source),
        ["t.rs:3: `if let`: write a `match` that names each case"]
    );
}

#[test]
fn if_let_is_reported_in_a_macro() {
    let message = "`if let`: write a `match` that names each case";
    let source = "proptest! {\n    fn t() {\n        if let Some(n) = x { g(n); }\n        if a && let Some(n) = x { g(n); }\n    }\n}";
    assert_eq!(
        findings(source),
        [
            format!("t.rs:3: {message}"),
            format!("t.rs:4: {message}")
        ]
    );
    let others = "proptest! {\n    fn t() {\n        if a { g(); }\n        let n = 1;\n        while let Some(n) = x { let m = n; }\n    }\n}";
    assert_eq!(findings(others), Vec::<String>::new());
}

#[test]
fn integer_arms_are_sorted_by_value() {
    let sorted = "fn f(x: u16) { match x { 2_u16 => (), 10_u16 => (), 0x10 => (), 1_000 => (), _ => () } }";
    assert_eq!(findings(sorted), Vec::<String>::new());
    let unsorted = "fn f(x: u8) { match x { 10_u8 => (), 2_u8 => (), _ => () } }";
    assert_eq!(
        findings(unsorted),
        ["t.rs:1: match arm `2_u8` comes before `10_u8`"]
    );
}

#[test]
fn keep_comments_keep_the_order() {
    let fields =
        "// The guard drops before the data.\n// hardening: keep\nstruct S {\n    guard: u8,\n    data: u8,\n}";
    assert_eq!(findings(fields), Vec::<String>::new());
    let variants = "// The steps of the protocol.\n// hardening: keep\n#[derive(Debug)]\nenum E {\n    B,\n    A,\n}";
    assert_eq!(findings(variants), Vec::<String>::new());
    let arms = "fn f(x: u8) {\n    // hardening: keep\n    match x {\n        2 => (),\n        1 => (),\n        _ => (),\n    }\n}";
    assert_eq!(findings(arms), Vec::<String>::new());
    // A comment two lines above does not count.
    let too_far = "// hardening: keep\n\nstruct S {\n    b: u8,\n    a: u8,\n}";
    assert_eq!(
        findings(too_far),
        ["t.rs:5: field `a` comes before `b`"]
    );
}

#[test]
fn layout_and_serde_keep_the_order_of_fields() {
    let layout = "#[repr(C)]\nstruct Header { size: u32, kind: u8 }";
    assert_eq!(findings(layout), Vec::<String>::new());
    let serde = "#[derive(serde::Deserialize, serde::Serialize)]\nstruct Row { name: String, age: u8 }";
    assert_eq!(findings(serde), Vec::<String>::new());
    let conditional = "#[cfg_attr(feature = \"serde\", derive(Serialize))]\nstruct Row { name: String, age: u8 }";
    assert_eq!(
        findings(conditional),
        Vec::<String>::new()
    );
    let other_condition = "#[cfg_attr(test, derive(Debug))]\nstruct S { b: u8, a: u8 }";
    assert_eq!(
        findings(other_condition),
        ["t.rs:2: field `a` comes before `b`"]
    );
    let discriminants = "#[repr(u8)]\nenum Kind { B, A }";
    assert_eq!(
        findings(discriminants),
        Vec::<String>::new()
    );
    let unsorted = "#[derive(Debug)]\nstruct S { b: u8, a: u8 }";
    assert_eq!(
        findings(unsorted),
        ["t.rs:2: field `a` comes before `b`"]
    );
}

#[test]
fn let_else_is_reported() {
    let with_match = "fn f(x: Option<u8>) -> u8 {\n    let n = match x {\n        None => return 0,\n        Some(n) => n,\n    };\n    n\n}";
    assert_eq!(
        findings(with_match),
        Vec::<String>::new()
    );
    let with_else = "fn f(x: Option<u8>) -> u8 {\n    let Some(n) = x else {\n        return 0;\n    };\n    n\n}";
    assert_eq!(
        findings(with_else),
        ["t.rs:2: `let … else`: write a `match` that names each case"]
    );
}

#[test]
fn lints_of_a_forced_value_stay_on() {
    for source in [
        "#[expect(clippy::unwrap_used)]\nfn f() {}",
        "#[expect(clippy::expect_used, reason = \"r\")]\nfn f() {}",
        "#[allow(clippy::panic, clippy::unwrap_used)]\nfn f() {}",
        "#[warn(clippy::unwrap_used)]\nfn f() {}",
        "#[cfg_attr(test, allow(clippy::unwrap_used))]\nfn f() {}",
        "#![allow(clippy::restriction)]\nfn f() {}",
        "fn f() {\n    #[expect(clippy::unwrap_used)]\n    let x = y.unwrap();\n}",
        "m! {\n    #[allow(clippy::expect_used)]\n    fn f() {}\n}",
        "m! {\n    mod a {\n        #![allow(clippy::expect_used)]\n    }\n}",
    ] {
        let found = findings(source);
        assert_eq!(found.len(), 1, "{source}");
        assert!(
            found.concat().ends_with(LINT_OFF),
            "{source}"
        );
    }
}

#[test]
fn match_arms_are_sorted() {
    let source = "enum E { A, B }\nfn f(e: E) {\n    match e {\n        E::B => (),\n        E::A => (),\n    }\n}";
    assert_eq!(
        findings(source),
        ["t.rs:5: match arm `E::A` comes before `E::B`"]
    );
}

#[test]
fn names_are_sorted_in_each_part() {
    let two_parts = "pub fn b() {}\nfn a() {}";
    assert_eq!(
        findings(two_parts),
        Vec::<String>::new()
    );
    let one_part = "fn b() {}\nfn a() {}";
    assert_eq!(
        findings(one_part),
        ["t.rs:1: `b` (line 1) is out of order: `a` (line 2) comes here"]
    );
}

#[test]
fn none_that_stays_none_is_reported() {
    let source =
        "fn f(x: Option<u8>) {\n    let n = match x {\n        None => None,\n        Some(n) => g(n),\n    };\n}";
    assert_eq!(
        findings(source),
        [format!("t.rs:3: {NONE_STAYS_NONE}")]
    );
    let other_value =
        "fn f(x: Option<u8>) {\n    let n = match x {\n        None => Some(0),\n        Some(_) => None,\n    };\n}";
    assert_eq!(
        findings(other_value),
        Vec::<String>::new()
    );
    let exit = "fn f(x: Option<u8>) -> Option<u8> {\n    match x {\n        None => return None,\n        Some(n) => return g(n),\n    }\n}";
    assert_eq!(findings(exit), Vec::<String>::new());
}

#[test]
fn only_the_active_rules_report() {
    let source = "fn b() { if a { c(); } else { d()?; } }\nfn a() {}";
    let all = check_source("t.rs", source, &ActiveRules::All);
    assert_eq!(all.len(), 3, "{all:?}");
    // The list can have rules of other tools.
    let arguments = [
        "--rules=no-else,order-kotlin".to_owned(),
        "t.rs".to_owned(),
    ];
    let active = ActiveRules::of_arguments(&arguments);
    assert_eq!(
        check_source("t.rs", source, &active),
        [format!("t.rs:1: {ELSE}")]
    );
    let none = ActiveRules::of_arguments(&["--rules=".to_owned()]);
    assert_eq!(
        check_source("t.rs", source, &none),
        Vec::<String>::new()
    );
    // Without the rules, a file that does not parse is still an error.
    assert_eq!(
        check_source("t.rs", "fn", &none).len(),
        1
    );
}

#[test]
fn other_attributes_are_accepted() {
    for source in [
        "#[expect(clippy::panic)]\nfn f() {}",
        "#[deny(clippy::unwrap_used)]\nfn f() {}",
        "#[doc = \"clippy::unwrap_used\"]\nfn f() {}",
        "m! {\n    #[expect(clippy::panic)]\n    fn f() {}\n}",
    ] {
        assert_eq!(
            findings(source),
            Vec::<String>::new(),
            "{source}"
        );
    }
}

/// The places of `section` in order-rust.md, from its table or from its list.
fn places(section: &str) -> Vec<&'static str> {
    let (_, text) = include_str!("../../../prompts-export/apply-guidelines-generated/rules/order-rust.md")
        .split_once(&format!("\n## {section}\n"))
        .unwrap();
    return text
        .lines()
        .take_while(|line| return !line.starts_with("## "))
        .filter(|line| return line.trim_start_matches("| ").starts_with(char::is_numeric))
        .map(|line| {
            return line
                .trim_start_matches("| ")
                .trim_start_matches(char::is_numeric)
                .trim_start_matches(['.', ' ', '|'])
                .split(" |")
                .next()
                .unwrap();
        })
        .collect();
}

#[test]
fn question_marks_that_are_not_exits_are_accepted() {
    let fields = "fn f(x: u8) {\n    debug!(?x, y = ?x, \"text\");\n}";
    assert_eq!(findings(fields), Vec::<String>::new());
    let bound = "fn f<T: ?Sized>(x: &T) {}\nm! { fn g<T: ?Sized>(x: &T, y: &(impl ?Sized + A)) {} }";
    assert_eq!(findings(bound), Vec::<String>::new());
    let repetition = "macro_rules! m {\n    ($x:expr $(, $y:expr)? $(,)?) => { $x $(+ $y)? };\n}";
    assert_eq!(
        findings(repetition),
        Vec::<String>::new()
    );
}

#[test]
fn rust_files_are_found_in_sub_folders() {
    let dir = env::temp_dir().join(format!("hardening-{}", process::id()));
    fs::create_dir_all(dir.join("a/b")).unwrap();
    fs::write(dir.join("a/b/c.rs"), "").unwrap();
    fs::write(dir.join("a/notes.md"), "").unwrap();
    let files = rust_files(&dir).unwrap();
    fs::remove_dir_all(&dir).unwrap();
    assert_eq!(
        files,
        [dir.join("a/b/c.rs").display().to_string()]
    );
}

/// `code` without its spaces: `cargo fmt` writes them again after the fix.
fn squeezed(code: &str) -> String {
    return code.split_whitespace().collect();
}

#[test]
fn struct_fields_and_literals_are_sorted() {
    let fields = "struct S {\n    b: u8,\n    a: u8,\n}";
    assert_eq!(
        findings(fields),
        ["t.rs:3: field `a` comes before `b`"]
    );
    let literal = "struct S { a: u8, b: u8 }\nfn f() -> S {\n    S { b: 1, a: 2 }\n}";
    assert_eq!(
        findings(literal),
        ["t.rs:3: field `a` comes before `b`"]
    );
    let variant_fields = "enum E {\n    V {\n        b: u8,\n        a: u8,\n    },\n}";
    assert_eq!(
        findings(variant_fields),
        ["t.rs:4: field `a` comes before `b`"]
    );
    let pattern = "fn f(x: S) {\n    let S { b, a } = x;\n}";
    assert_eq!(
        findings(pattern),
        ["t.rs:2: field `a` comes before `b`"]
    );
}

#[test]
fn struct_literals_with_code_keep_their_order() {
    // Rust runs the values in the order of the text.
    let source = "struct S { a: u8, b: u8 }\nfn f() -> S {\n    S { b: g(), a: 2 }\n}";
    assert_eq!(findings(source), Vec::<String>::new());
}

#[test]
fn the_body_of_a_while_let_is_checked() {
    let source = "fn f() {\n    while let Some(n) = next() {\n        if let Some(m) = n {\n            g(m);\n        }\n    }\n}";
    assert_eq!(
        findings(source),
        ["t.rs:3: `if let`: write a `match` that names each case"]
    );
}

#[test]
fn the_fix_can_run_only_one_rule() {
    let source = "fn b(x: bool) {\n    if x {\n        return;\n    } else {\n        c();\n    }\n}\n\nfn a() {}\n";
    let order = ActiveRules::Listed(vec!["order-rust".to_owned()]);
    let sorted = fix_source(source, &order).unwrap();
    assert!(
        sorted.starts_with("fn a() {}\n\nfn b("),
        "{sorted}"
    );
    assert!(sorted.contains("else"), "{sorted}");
    let no_else = ActiveRules::Listed(vec!["no-else".to_owned()]);
    let early = fix_source(source, &no_else).unwrap();
    assert!(early.starts_with("fn b("), "{early}");
    assert!(!early.contains("else"), "{early}");
}

#[test]
fn the_fix_cuts_a_wide_comment() {
    let long = "abcd ".repeat(23);
    let short = "abcd ".repeat(22);
    for Wide { after, before } in [
        Wide {
            after: format!(
                "// {}\n// efgh\n// hardening-rule: order\nfn f() {{}}\n",
                long.trim()
            ),
            before: format!("// {long}efgh\n// hardening-rule: order\nfn f() {{}}\n"),
        },
        Wide {
            after: format!(
                "//! {}\n//! efgh\n\nfn f() {{}}\n",
                long.trim()
            ),
            before: format!("//! {long}efgh\n\nfn f() {{}}\n"),
        },
        // The words go to the second line.
        Wide {
            after: format!(
                "mod a {{\n    /// {}\n    /// efgh ijkl\n    fn f() {{}}\n}}\n",
                short.trim()
            ),
            before: format!("mod a {{\n    /// {short}efgh\n    /// ijkl\n    fn f() {{}}\n}}\n"),
        },
        // Each section has its own 2 lines.
        Wide {
            after: format!(
                "/// One.\n/// Two.\n///\n/// # Errors\n///\n/// {}\n/// efgh\nfn f() {{}}\n",
                long.trim()
            ),
            before: format!("/// One.\n/// Two.\n///\n/// # Errors\n///\n/// {long}efgh\nfn f() {{}}\n"),
        },
    ] {
        assert_eq!(fixed(&before), after);
        assert_eq!(findings(&after), Vec::<String>::new());
    }
}

#[test]
fn the_fix_keeps_a_file_that_it_cannot_parse() {
    let error = fix_source("fn", &ActiveRules::All).unwrap_err();
    assert!(
        matches!(error, FixError::Parse(_)),
        "{error}"
    );
}

/// More than 2 lines, a cut before a sign of Markdown, a list, and a block: a person writes them again.
#[test]
fn the_fix_keeps_a_wide_comment_that_it_cannot_cut() {
    let words = "abcd ".repeat(23);
    for comment in [
        format!("// {words}{words}abcd"),
        format!("// {words}a - abcd"),
        format!("// - {words}abcd"),
        format!("/* {words}abcd */"),
        format!("// {words}\n//\n// abcd {words}"),
    ] {
        let source = format!("{comment}\nfn f() {{}}\n");
        assert_eq!(fixed(&source), source);
        assert_eq!(findings(&source).len(), 1, "{source}");
    }
}

/// Without its `else`, each of these codes would need a new function, change its behaviour, or lose the
/// place of a comment.
#[test]
fn the_fix_keeps_an_else_that_is_not_simple() {
    for body in [
        "    let a = if x { 1 } else { 2 };\n    return a;\n",
        "    if let Some(a) = b() {\n        return a;\n    } else {\n        return 2;\n    }\n",
        "    if x {\n        return 1;\n    } else {\n        let a = 2;\n        b(a);\n    }\n    return a;\n",
        "    return b(|| {\n        if x { 1 } else { 2 }\n    });\n",
        "    if x {\n        return 1;\n    }\n    // Why.\n    else {\n        return 2;\n    }\n",
        "    if x {\n        b();\n    } else {\n        c();\n    }\n    return 1;\n",
        "    if let Some(a) = b() {\n        a\n    } else if x {\n        1\n    } else {\n        2\n    }\n",
        "    match b() {\n        A => if x { 1 } else { 2 },\n        B => 3,\n    }\n",
        "    a();\n    if x {\n        return 1;\n    } else {\n        fn a() {}\n        return 2;\n    }\n",
        "    #[cfg(unix)]\n    if x {\n        return 1;\n    } else {\n        return 2;\n    }\n",
    ] {
        let source = format!("fn f(x: bool) -> u8 {{\n{body}}}\n");
        assert_eq!(fixed(&source), source);
    }
}

#[test]
fn the_fix_keeps_an_order_that_has_a_meaning() {
    for source in [
        // The fields drop in their order, and the variants can have a number.
        "struct S {\n    b: u8,\n    a: u8,\n}\n",
        "enum E {\n    B,\n    A,\n}\n",
        // The values run in their order.
        "fn f() {\n    g(S { b: c(), a: d() });\n}\n",
        // The first arm that matches wins.
        "fn f(x: u8) {\n    match x {\n        5..=9 => a(),\n        1 => b(),\n        _ => c(),\n    }\n}\n",
        "fn f(x: u8) {\n    // Why.\n    // hardening: keep\n    match x {\n        2 => a(),\n        1 => b(),\n        _ => c(),\n    }\n}\n",
        // A macro comes before its first use.
        "macro_rules! m {\n    () => {};\n}\n\nfn b() {}\n\nfn a() {}\n",
        "#[macro_use]\nmod z;\n\nmod a;\n",
        // Nobody knows the place of these comments.
        "fn b() {}\n\n// --- Read ---\n\nfn a() {}\n",
        "fn b() {}\n\nfn a() {}\n\n// The end.\n",
        "/*\n Why.\n*/\nfn b() {}\n\nfn a() {}\n",
        "fn b() {} fn a() {}\n",
    ] {
        assert_eq!(fixed(source), source);
    }
}

#[test]
fn the_fix_removes_a_simple_else() {
    for Fix { after, before } in [
        // The `if` leaves.
        Fix {
            after: "fn f() {\n    if x {\n        return;\n    }\n// Why.\n        a()\n;    b();\n}\n",
            before: "fn f() {\n    if x {\n        return;\n    } else {\n        // Why.\n        a()\n    }\n    b();\n}\n",
        },
        // The `if` ends a function with a value, without a value, and a loop.
        Fix {
            after: "fn f() -> u8 {\n    if x {\n        return 1; // One.\n    }\nreturn 2;\n}\n",
            before: "fn f() -> u8 {\n    if x {\n        1 // One.\n    } else {\n        2\n    }\n}\n",
        },
        Fix {
            after: "fn f() {\n    if x {\n        a();\nreturn;\n}\nif y {\n        b();\nreturn;\n}\nc();\n}\n",
            before: "fn f() {\n    if x {\n        a()\n    } else if y {\n        b();\n    } else {\n        c();\n    }\n}\n",
        },
        Fix {
            after: "fn f() {\n    for a in b {\n        if x {\n            a();\ncontinue;\n}\nb();\n    }\n}\n",
            before: "fn f() {\n    for a in b {\n        if x {\n            a();\n        } else {\n            b();\n        }\n    }\n}\n",
        },
        // The `return` goes in each branch.
        Fix {
            after: "fn f() -> u8 {\n    if x {return 1; }\nif y {return 2; }\nreturn 3;\n}\n",
            before: "fn f() -> u8 {\n    return if x { 1 } else if y { 2 } else { 3 };\n}\n",
        },
    ] {
        let found = fixed(before);
        assert_eq!(
            squeezed(&found),
            squeezed(after),
            "{found}"
        );
        assert_eq!(
            findings(&found),
            Vec::<String>::new(),
            "{found}"
        );
    }
}

#[test]
fn the_fix_sorts_with_the_comments() {
    for Fix { after, before } in [
        Fix {
            after: "//! Doc.\n\nconst A: u8 = 1; // One.\nconst B: u8 = 2;\n\n/// Reads.\n// Why.\n#[inline]\nfn a() {}\n\nfn b() {}\n",
            before: "//! Doc.\n\nfn b() {}\n\n/// Reads.\n// Why.\n#[inline]\nfn a() {}\n\nconst B: u8 = 2;\nconst A: u8 = 1; // One.\n",
        },
        Fix {
            after: "struct A;\n\nimpl A {\n    // One.\n    fn a() {}\n\n    fn b() {}\n}\n\nstruct B;\n",
            before: "struct B;\nstruct A;\n\nimpl A {\n    fn b() {}\n    // One.\n    fn a() {}\n}\n",
        },
        // `cargo fmt` would mix them without the blank line.
        Fix {
            after: "pub mod b;\npub mod c;\n\nmod a;\n",
            before: "pub mod c;\n\nmod a;\n\npub mod b;\n",
        },
        Fix {
            after: "fn f(x: E) {\n    match x {\n        // One.\n        E::A => a(),\n        E::B => {\n            b();\n        }\n        _ => c(),\n    }\n}\n",
            before: "fn f(x: E) {\n    match x {\n        E::B => {\n            b();\n        }\n        // One.\n        E::A => a(),\n        _ => c(),\n    }\n}\n",
        },
        // The last arm has no comma.
        Fix {
            after: "fn f(x: E) {\n    match x {\n        E::A => a(), // One.\n        E::B => b(),\n    }\n}\n",
            before: "fn f(x: E) {\n    match x {\n        E::B => b(),\n        E::A => a() // One.\n    }\n}\n",
        },
        Fix {
            after: "fn f(S { a, b, .. }: S) {\n    g(T { c: 1, d });\n}\n",
            before: "fn f(S { b, a, .. }: S) {\n    g(T { d, c: 1 });\n}\n",
        },
        Fix {
            after: "fn f() {\n    g(T {\n        a: 1, // One.\n        // Two.\n        b: 2,\n    });\n}\n",
            before: "fn f() {\n    g(T {\n        // Two.\n        b: 2,\n        a: 1, // One.\n    });\n}\n",
        },
    ] {
        assert_eq!(fixed(before), after);
        assert_eq!(
            findings(after),
            Vec::<String>::new(),
            "{after}"
        );
    }
}

#[test]
fn the_rule_gives_the_order_of_the_checker() {
    let in_file = |code: &str| return code.to_owned();
    assert_section(
        "File",
        &[
            Place {
                code: "mod N;",
                name: "`mod`",
            },
            Place {
                code: "use a::N;",
                name: "`use`",
            },
            Place {
                code: "type N = fn();",
                name: "`type`",
            },
            Place {
                code: "const N: u8 = 1;",
                name: "`const` and `static`",
            },
            Place {
                code: "struct N;",
                name: "Types, each one followed by its `impl` blocks",
            },
            Place {
                code: "impl N {}",
                name: "`impl` blocks of the types that the file does not declare",
            },
            Place {
                code: "fn N() {}",
                name: "Functions",
            },
            Place {
                code: "#[cfg(test)]\nmod tests {}",
                name: "The `tests` module",
            },
        ],
        in_file,
    );
    assert_section(
        "Types",
        &[
            Place {
                code: "trait N {}",
                name: "`trait`",
            },
            Place {
                code: "enum N {}",
                name: "`enum`",
            },
            Place {
                code: "struct N;",
                name: "`struct`",
            },
            Place {
                code: "union N { a: u8 }",
                name: "`union`",
            },
        ],
        in_file,
    );
    assert_section(
        "Body of an impl",
        &[
            Place {
                code: "type N = u8;",
                name: "`type`",
            },
            Place {
                code: "const N: u8 = 1;",
                name: "`const`",
            },
            Place {
                code: "fn N() {}",
                name: "Functions",
            },
        ],
        |code| return format!("impl T for S {{\n{code}\n}}"),
    );
}

#[test]
fn tuple_types_are_reported() {
    for source in [
        "fn f() -> (u8, u8) {}",
        "fn f(x: &[(u8, u8)]) {}",
        "fn f(x: impl Fn((u8, u8))) {}",
        "fn f() {\n    let x: Vec<(u8, u8)> = g();\n}",
        "fn f() {\n    g::<(u8, u8)>();\n}",
        "struct S {\n    a: Option<(u8, u8)>,\n}",
        "trait T {\n    fn f() -> (u8, u8);\n}",
        "impl S {\n    const A: (u8, u8) = (1, 2);\n}",
        "impl S {\n    fn f() -> (u8,) {}\n}",
        "impl From<(u8, u8)> for S {}",
        "impl Iterator for S {\n    type Item = (u8, u8);\n}",
        "impl T for S {\n    fn f() {\n        fn g(x: (u8, u8)) {}\n    }\n}",
        "impl T for S {\n    fn f() {\n        impl S {\n            fn g(x: (u8, u8)) {}\n        }\n    }\n}",
    ] {
        let found = findings(source);
        assert_eq!(found.len(), 1, "{source}");
        assert!(
            found.concat().ends_with(TUPLE),
            "{source}"
        );
    }
}

#[test]
fn tuples_without_a_written_type_are_accepted() {
    for source in [
        "fn f() -> Result<(), E> {}",
        "fn f() {\n    let (a, b) = (1, 2);\n}",
        "fn f() {\n    for (index, x) in y.iter().enumerate() {}\n}",
        "fn f() {\n    match (a, b) {\n        (1, 2) => {}\n    }\n}",
        "impl T for S {\n    const A: (u8, u8) = (1, 2);\n}",
        "impl T for S {\n    fn f(x: (u8, u8)) -> (u8, u8) {}\n}",
    ] {
        assert_eq!(
            findings(source),
            Vec::<String>::new(),
            "{source}"
        );
    }
}

#[test]
fn unparsable_files_are_reported() {
    assert_eq!(
        findings("fn ("),
        ["t.rs:1: cannot parse: cannot parse string into token stream"]
    );
}

#[test]
fn variants_are_sorted() {
    let source = "enum E {\n    B,\n    A,\n}";
    assert_eq!(
        findings(source),
        ["t.rs:3: variant `A` comes before `B`"]
    );
}

#[test]
fn while_let_is_accepted() {
    let source = "fn f() {\n    while a && let Some(n) = next() {\n        g(n);\n    }\n}";
    assert_eq!(findings(source), Vec::<String>::new());
}
