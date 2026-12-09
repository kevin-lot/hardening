use super::{check_source, rust_files};

#[test]
fn a_catch_all_arm_stays_last() {
    let source = "fn f(x: u8) { match x { 2 => (), 10 => (), _ => () } }";
    assert_eq!(findings(source), Vec::<String>::new());
}

#[test]
fn an_impl_comes_right_after_its_type() {
    let source = "struct A; impl A {} impl std::fmt::Display for A {} struct B; impl B {}";
    assert_eq!(findings(source), Vec::<String>::new());
    let source = "struct A; struct B; impl B {} impl A {}";
    assert_eq!(
        findings(source),
        ["t.rs:1: `B` (line 1) is out of order: `impl A` (line 1) comes here"]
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
    let guarded =
        "fn f(x: Option<u8>) { match x { Some(n) if n > 1 => (), None => (), Some(_) => () } }";
    assert_eq!(findings(guarded), Vec::<String>::new());
    let same_head = "fn f(x: Option<Option<u8>>) { match x { Some(None) => (), Some(Some(_)) => (), None => () } }";
    assert_eq!(findings(same_head), Vec::<String>::new());
}

#[test]
fn derived_comparisons_keep_the_business_order() {
    let source = "#[derive(PartialEq, PartialOrd)]\nenum Rank { Jack, Queen, King }";
    assert_eq!(findings(source), Vec::<String>::new());
    let source =
        "#[derive(Eq, Ord, PartialEq, PartialOrd)]\nstruct Version { major: u8, minor: u8 }";
    assert_eq!(findings(source), Vec::<String>::new());
}

#[test]
fn explicit_discriminants_keep_the_order_of_variants() {
    let source = "enum Code { Ok = 0, Error = 1 }";
    assert_eq!(findings(source), Vec::<String>::new());
}

/// The findings in `source`, as the file `t.rs`.
fn findings(source: &str) -> Vec<String> {
    check_source("t.rs", source)
}

#[test]
fn groups_come_in_order() {
    let source = "use std::fmt;\nconst A: u8 = 1;\ntype B = u8;\nstruct C;\nfn d() {}\n\
                  #[cfg(test)]\nmod tests {}";
    assert_eq!(findings(source), Vec::<String>::new());
    let source = "fn d() {}\nstruct C;";
    assert_eq!(
        findings(source),
        ["t.rs:1: `d` (line 1) is out of order: `C` (line 2) comes here"]
    );
}

#[test]
fn keep_comments_keep_the_order() {
    let source = "// The guard drops before the data.\n// order-check: keep\nstruct S {\n    guard: u8,\n    data: u8,\n}";
    assert_eq!(findings(source), Vec::<String>::new());
    let source = "// The steps of the protocol.\n// order-check: keep\n#[derive(Debug)]\nenum E {\n    B,\n    A,\n}";
    assert_eq!(findings(source), Vec::<String>::new());
    let source = "fn f(x: u8) {\n    // order-check: keep\n    match x {\n        2 => (),\n        1 => (),\n        _ => (),\n    }\n}";
    assert_eq!(findings(source), Vec::<String>::new());
    // A comment two lines above does not count.
    let source = "// order-check: keep\n\nstruct S {\n    b: u8,\n    a: u8,\n}";
    assert_eq!(findings(source), ["t.rs:5: field `a` comes before `b`"]);
}

#[test]
fn layout_and_serde_keep_the_order_of_fields() {
    let source = "#[repr(C)]\nstruct Header { size: u32, kind: u8 }";
    assert_eq!(findings(source), Vec::<String>::new());
    let source =
        "#[derive(serde::Deserialize, serde::Serialize)]\nstruct Row { name: String, id: u8 }";
    assert_eq!(findings(source), Vec::<String>::new());
    let source = "#[repr(u8)]\nenum Kind { B, A }";
    assert_eq!(findings(source), Vec::<String>::new());
    let source = "#[derive(Debug)]\nstruct S { b: u8, a: u8 }";
    assert_eq!(findings(source), ["t.rs:2: field `a` comes before `b`"]);
}

#[test]
fn let_else_is_reported() {
    let source = "fn f(x: Option<u8>) -> u8 {\n    let n = match x {\n        None => return 0,\n        Some(n) => n,\n    };\n    n\n}";
    assert_eq!(findings(source), Vec::<String>::new());
    let source = "fn f(x: Option<u8>) -> u8 {\n    let Some(n) = x else {\n        return 0;\n    };\n    n\n}";
    assert_eq!(
        findings(source),
        ["t.rs:2: `let … else`: write a `match` that names each case"]
    );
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
    let source = "pub fn b() {}\nfn a() {}";
    assert_eq!(findings(source), Vec::<String>::new());
    let source = "fn b() {}\nfn a() {}";
    assert_eq!(
        findings(source),
        ["t.rs:1: `b` (line 1) is out of order: `a` (line 2) comes here"]
    );
}

#[test]
fn rust_files_are_found_in_sub_folders() {
    let dir = std::env::temp_dir().join(format!("order-check-{}", std::process::id()));
    std::fs::create_dir_all(dir.join("a/b")).unwrap();
    std::fs::write(dir.join("a/b/c.rs"), "").unwrap();
    std::fs::write(dir.join("a/notes.md"), "").unwrap();
    let files = rust_files(&dir);
    std::fs::remove_dir_all(&dir).unwrap();
    assert_eq!(files, [dir.join("a/b/c.rs").display().to_string()]);
}

#[test]
fn struct_fields_and_literals_are_sorted() {
    let source = "struct S {\n    b: u8,\n    a: u8,\n}";
    assert_eq!(findings(source), ["t.rs:3: field `a` comes before `b`"]);
    let source = "struct S { a: u8, b: u8 }\nfn f() -> S {\n    S { b: 1, a: 2 }\n}";
    assert_eq!(findings(source), ["t.rs:3: field `a` comes before `b`"]);
    let source = "enum E {\n    V {\n        b: u8,\n        a: u8,\n    },\n}";
    assert_eq!(findings(source), ["t.rs:4: field `a` comes before `b`"]);
    let source = "fn f(x: S) {\n    let S { b, a } = x;\n}";
    assert_eq!(findings(source), ["t.rs:2: field `a` comes before `b`"]);
}

#[test]
fn struct_literals_with_code_keep_their_order() {
    // Rust runs the values in the order of the text.
    let source = "struct S { a: u8, b: u8 }\nfn f() -> S {\n    S { b: g(), a: 2 }\n}";
    assert_eq!(findings(source), Vec::<String>::new());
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
    assert_eq!(findings(source), ["t.rs:3: variant `A` comes before `B`"]);
}
