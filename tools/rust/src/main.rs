//! Checks the order of the Rust code (prompts/apply-guidelines/rules/order-rust.md), and the `let … else` of
//! rule no-else. It reports, and never changes the code.
//! Usage: `cargo run -- [FILE…]`. By default: the `*.rs` files under `crates/`.

use std::collections::HashSet;
use std::path::Path;
use std::process::ExitCode;

use quote::ToTokens as _;
use syn::spanned::Spanned as _;
use syn::visit::{self, Visit};

/// The sort key of a match arm: integers by value, then the other patterns by text.
type ArmKey = (bool, i128, String);

/// The findings in one file.
struct Checker {
    file: String,
    findings: Vec<String>,
    /// The lines of the comments `// order-check: keep`.
    kept: HashSet<usize>,
}

impl Checker {
    /// Reports the first entry of `entries` that is not where the order puts it.
    fn check_entries(&mut self, entries: &[Entry]) {
        let expected = expected_order(entries);
        let (found, wanted) = match (0..entries.len())
            .map(|at| (at, expected[at]))
            .find(|(at, wanted)| at != wanted)
        {
            Some((found, wanted)) => (found, wanted),
            _ => return,
        };
        let message = format!(
            "{} is out of order: {} comes here",
            entries[found].label(),
            entries[wanted].label()
        );
        self.report(entries[found].line, &message);
    }

    /// Reports the named fields of `fields` that are not in alphabetical order.
    fn check_fields(&mut self, fields: &syn::Fields) {
        if let syn::Fields::Named(named) = fields {
            let names: Vec<_> = named
                .named
                .iter()
                .filter_map(|f| f.ident.as_ref())
                .map(|i| (i.to_string(), line(i.span())))
                .collect();
            self.check_names(&names, "field");
        }
    }

    /// Reports names that are not in alphabetical order.
    fn check_names(&mut self, names: &[(String, usize)], what: &str) {
        let pair = match names.windows(2).find(|pair| pair[0].0 > pair[1].0) {
            None => return,
            Some(pair) => pair,
        };
        let message = format!("{what} `{}` comes before `{}`", pair[1].0, pair[0].0);
        self.report(pair[1].1, &message);
    }

    /// Whether a comment `// order-check: keep` is just above one of the lines from `first` to
    /// `last`.
    fn is_kept(&self, first: usize, last: usize) -> bool {
        (first..=last).any(|at| self.kept.contains(&at.saturating_sub(1)))
    }

    fn report(&mut self, line: usize, message: &str) {
        self.findings
            .push(format!("{}:{line}: {message}", self.file));
    }
}

impl Visit<'_> for Checker {
    fn visit_expr_match(&mut self, node: &syn::ExprMatch) {
        let at = line(node.match_token.span);
        if let Some(keys) = arm_keys(&node.arms).filter(|_| !self.is_kept(at, at)) {
            let pair = match keys.windows(2).find(|pair| pair[0].0 > pair[1].0) {
                None => {
                    visit::visit_expr_match(self, node);
                    return;
                }
                Some(pair) => pair,
            };
            let message = format!("match arm `{}` comes before `{}`", pair[1].0.2, pair[0].0.2);
            self.report(pair[1].1, &message);
        }
        visit::visit_expr_match(self, node);
    }

    /// Rust runs the values of a struct literal in the order of the text: a literal with a value
    /// that runs code keeps its order.
    fn visit_expr_struct(&mut self, node: &syn::ExprStruct) {
        let at = line(node.path.span());
        if !self.is_kept(at, at) && node.fields.iter().all(|f| runs_no_code(&f.expr)) {
            let names: Vec<_> = node.fields.iter().filter_map(member_name).collect();
            self.check_names(&names, "field");
        }
        visit::visit_expr_struct(self, node);
    }

    fn visit_item_enum(&mut self, node: &syn::ItemEnum) {
        if !keeps_order(&node.attrs) && !self.is_kept(line(node.span()), line(node.ident.span())) {
            // A value `A = 1` gives the number of a variant: the variants keep their order.
            if node.variants.iter().all(|v| v.discriminant.is_none()) {
                let names: Vec<_> = node
                    .variants
                    .iter()
                    .map(|v| (v.ident.to_string(), line(v.ident.span())))
                    .collect();
                self.check_names(&names, "variant");
            }
            for variant in &node.variants {
                self.check_fields(&variant.fields);
            }
        }
        visit::visit_item_enum(self, node);
    }

    fn visit_item_impl(&mut self, node: &syn::ItemImpl) {
        let entries: Vec<_> = node.items.iter().filter_map(Entry::of_impl_item).collect();
        self.check_entries(&entries);
        visit::visit_item_impl(self, node);
    }

    fn visit_item_mod(&mut self, node: &syn::ItemMod) {
        if let Some((_, items)) = &node.content {
            let entries: Vec<_> = items.iter().filter_map(Entry::of_item).collect();
            self.check_entries(&entries);
        }
        visit::visit_item_mod(self, node);
    }

    fn visit_item_struct(&mut self, node: &syn::ItemStruct) {
        if !keeps_order(&node.attrs) && !self.is_kept(line(node.span()), line(node.ident.span())) {
            self.check_fields(&node.fields);
        }
        visit::visit_item_struct(self, node);
    }

    /// Reports a `let … else` (rule no-else): a `match` names each case.
    fn visit_local(&mut self, node: &syn::Local) {
        if node
            .init
            .as_ref()
            .is_some_and(|init| init.diverge.is_some())
        {
            self.report(
                line(node.let_token.span),
                "`let … else`: write a `match` that names each case",
            );
        }
        visit::visit_local(self, node);
    }

    fn visit_pat_struct(&mut self, node: &syn::PatStruct) {
        let names: Vec<_> = node
            .fields
            .iter()
            .filter_map(|f| match &f.member {
                syn::Member::Named(i) => Some((i.to_string(), line(i.span()))),
                syn::Member::Unnamed(_) => None,
            })
            .collect();
        self.check_names(&names, "field");
        visit::visit_pat_struct(self, node);
    }
}

/// One item, as the order sees it.
#[derive(Clone, Debug)]
struct Entry {
    group: Group,
    /// For an `impl` block: the name of its type.
    impl_of: Option<String>,
    line: usize,
    name: String,
    public: bool,
    /// For an `impl` block: its trait (empty for the inherent one).
    trait_name: String,
}

impl Entry {
    fn label(&self) -> String {
        match (&self.impl_of, self.trait_name.as_str()) {
            (Some(of), "") => format!("`impl {of}` (line {})", self.line),
            (Some(of), name) => format!("`impl {name} for {of}` (line {})", self.line),
            (None, _) => format!("`{}` (line {})", self.name, self.line),
        }
    }

    fn new(group: Group, name: String, public: bool, span: proc_macro2::Span) -> Self {
        Self {
            group,
            impl_of: None,
            line: line(span),
            name,
            public,
            trait_name: String::new(),
        }
    }

    fn of_impl_item(item: &syn::ImplItem) -> Option<Self> {
        let (group, ident, vis) = match item {
            syn::ImplItem::Const(c) => (Group::Const, &c.ident, &c.vis),
            syn::ImplItem::Fn(f) => (Group::Fn, &f.sig.ident, &f.vis),
            syn::ImplItem::Type(t) => (Group::Alias, &t.ident, &t.vis),
            _ => return None,
        };
        Some(Self::new(
            group,
            ident.to_string(),
            is_public(vis),
            ident.span(),
        ))
    }

    fn of_item(item: &syn::Item) -> Option<Self> {
        let span = item.span();
        let entry = |group, ident: &syn::Ident, vis| {
            Self::new(group, ident.to_string(), is_public(vis), span)
        };
        Some(match item {
            syn::Item::Const(i) => entry(Group::Const, &i.ident, &i.vis),
            syn::Item::Enum(i) => entry(Group::Type, &i.ident, &i.vis),
            syn::Item::ExternCrate(i) => entry(Group::Use, &i.ident, &i.vis),
            syn::Item::Fn(i) => entry(Group::Fn, &i.sig.ident, &i.vis),
            syn::Item::Impl(i) => {
                let mut impl_entry = Self::new(Group::ForeignImpl, String::new(), false, span);
                impl_entry.impl_of = Some(type_name(&i.self_ty));
                impl_entry.trait_name = i.trait_.as_ref().map_or_default(|t| path_text(&t.0));
                impl_entry.name = impl_entry.impl_of.clone().unwrap_or_default();
                impl_entry
            }
            syn::Item::Macro(i) => return proptest_entry(i, span),
            syn::Item::Mod(i) if is_test_module(i) => entry(Group::Test, &i.ident, &i.vis),
            syn::Item::Mod(i) => entry(Group::Mod, &i.ident, &i.vis),
            syn::Item::Static(i) => entry(Group::Const, &i.ident, &i.vis),
            syn::Item::Struct(i) => entry(Group::Type, &i.ident, &i.vis),
            syn::Item::Trait(i) => entry(Group::Type, &i.ident, &i.vis),
            syn::Item::Type(i) => entry(Group::Alias, &i.ident, &i.vis),
            syn::Item::Union(i) => entry(Group::Type, &i.ident, &i.vis),
            // `use` keeps the order of rustfmt: an empty name.
            syn::Item::Use(i) => Self::new(Group::Use, String::new(), is_public(&i.vis), span),
            _ => return None,
        })
    }
}

/// The groups of items in a file, in the order of `~/Documents/dev/CLAUDE.md` (Rust: "Order of
/// the items in a file"). Business order (reason 3): the checker compares the groups in this order.
#[derive(Clone, Copy, Debug, Eq, Ord, PartialEq, PartialOrd)]
enum Group {
    Mod,
    Use,
    Const,
    Alias,
    Type,
    ForeignImpl,
    Fn,
    Test,
}

fn arm_key(head: &str) -> ArmKey {
    match head.parse::<i128>() {
        Err(_) => (true, 0, head.trim_matches('"').to_owned()),
        Ok(number) => (false, number, String::new()),
    }
}

/// The sort keys of the arms of a match, or none when the arms can overlap: a guard, a binding
/// with `@`, a tuple, a slice, a range or a reference. A last catch-all arm is not sorted.
fn arm_keys(arms: &[syn::Arm]) -> Option<Vec<(ArmKey, usize)>> {
    let mut arms: Vec<_> = arms.iter().collect();
    if arms.last().is_some_and(|arm| is_catch_all(&arm.pat)) {
        arms.pop();
    }
    if arms.len() < 2 || arms.iter().any(|arm| matches!(arm.pat, syn::Pat::Guard(_))) {
        return None;
    }
    let mut heads = HashSet::new();
    let mut keys = Vec::new();
    for arm in arms {
        let cases: Vec<_> = match &arm.pat {
            syn::Pat::Or(or) => or.cases.iter().collect(),
            pat => vec![pat],
        };
        for case in &cases {
            if !heads.insert(pattern_head(case)?) {
                return None;
            }
        }
        keys.push((arm_key(&pattern_head(cases[0])?), line(arm.pat.span())));
    }
    Some(keys)
}

/// The findings in `source`, read from `file`.
fn check_source(file: &str, source: &str) -> Vec<String> {
    let mut checker = Checker {
        file: file.to_owned(),
        findings: Vec::new(),
        kept: kept_lines(source),
    };
    let syntax = match syn::parse_file(source) {
        Err(e) => {
            checker.report(line(e.span()), &format!("cannot parse: {e}"));
            return checker.findings;
        }
        Ok(syntax) => syntax,
    };
    let entries: Vec<_> = syntax.items.iter().filter_map(Entry::of_item).collect();
    checker.check_entries(&entries);
    checker.visit_file(&syntax);
    checker.findings
}

/// The positions of `entries` in the order: groups, then public first, then names. Each `impl`
/// of a type of the same list comes right after it, the inherent one first.
fn expected_order(entries: &[Entry]) -> Vec<usize> {
    let types: HashSet<&str> = entries
        .iter()
        .filter(|e| e.group == Group::Type)
        .map(|e| e.name.as_str())
        .collect();
    let attached = |e: &Entry| e.impl_of.as_deref().is_some_and(|of| types.contains(of));
    let mut main: Vec<usize> = (0..entries.len())
        .filter(|&i| !attached(&entries[i]))
        .collect();
    main.sort_by(|&a, &b| {
        let key = |e: &Entry| (e.group, !e.public, e.name.clone(), e.trait_name.clone());
        key(&entries[a]).cmp(&key(&entries[b]))
    });
    let mut order = Vec::new();
    for at in main {
        order.push(at);
        if entries[at].group != Group::Type {
            continue;
        }
        let mut impls: Vec<usize> = (0..entries.len())
            .filter(|&i| {
                attached(&entries[i]) && entries[i].impl_of.as_deref() == Some(&entries[at].name)
            })
            .collect();
        impls.sort_by(|&a, &b| entries[a].trait_name.cmp(&entries[b].trait_name));
        order.extend(impls);
    }
    order
}

fn is_catch_all(pat: &syn::Pat) -> bool {
    match pat {
        syn::Pat::Ident(i) => {
            i.subpat.is_none()
                && i.ident
                    .to_string()
                    .starts_with(|c: char| c.is_lowercase() || c == '_')
        }
        syn::Pat::Wild(_) => true,
        _ => false,
    }
}

fn is_public(vis: &syn::Visibility) -> bool {
    !matches!(vis, syn::Visibility::Inherited)
}

fn is_test_module(module: &syn::ItemMod) -> bool {
    module.ident == "tests"
        && module.attrs.iter().any(|a| {
            a.path().is_ident("cfg") && a.meta.to_token_stream().to_string().contains("test")
        })
}

/// Whether the order of the fields or of the variants of a type with `attrs` can change the
/// behaviour: a `#[repr]` gives the layout in memory, a derived `PartialOrd` or `Ord` compares in
/// this order (reason 3), and serde reads and writes the fields in this order (reason 2).
fn keeps_order(attrs: &[syn::Attribute]) -> bool {
    const ORDERED: [&str; 4] = ["Deserialize", "Ord", "PartialOrd", "Serialize"];
    attrs.iter().any(|a| {
        let text = a.meta.to_token_stream().to_string();
        a.path().is_ident("repr")
            || (a.path().is_ident("derive")
                && text
                    .split(|c: char| !c.is_alphanumeric() && c != '_')
                    .any(|word| ORDERED.contains(&word)))
    })
}

/// The lines of the comments `// order-check: keep`.
fn kept_lines(source: &str) -> HashSet<usize> {
    source
        .lines()
        .enumerate()
        .filter(|(_, text)| text.trim_start().starts_with("// order-check: keep"))
        .map(|(at, _)| at + 1)
        .collect()
}

fn line(span: proc_macro2::Span) -> usize {
    span.start().line
}

fn main() -> ExitCode {
    let mut files: Vec<String> = std::env::args().skip(1).collect();
    if files.is_empty() {
        files = rust_files(Path::new("crates"));
        // An empty list would check nothing: stop instead.
        assert!(
            !files.is_empty(),
            "no Rust file under crates/: run from the workspace"
        );
    }
    let mut findings = Vec::new();
    for file in &files {
        let source = std::fs::read_to_string(file).unwrap_or_default();
        findings.extend(check_source(file, &source));
    }
    for finding in &findings {
        eprintln!("{finding}");
    }
    if findings.is_empty() {
        return ExitCode::SUCCESS;
    }
    eprintln!(
        "{} finding(s): see prompts/apply-guidelines/rules/order-rust.md and no-else.md",
        findings.len()
    );
    ExitCode::FAILURE
}

fn member_name(field: &syn::FieldValue) -> Option<(String, usize)> {
    match &field.member {
        syn::Member::Named(i) => Some((i.to_string(), line(i.span()))),
        syn::Member::Unnamed(_) => None,
    }
}

fn path_text(path: &syn::Path) -> String {
    path.to_token_stream().to_string().replace(' ', "")
}

/// The head of a simple pattern: its path or its literal.
fn pattern_head(pat: &syn::Pat) -> Option<String> {
    match pat {
        syn::Pat::Ident(i) if i.subpat.is_none() && !is_catch_all(pat) => Some(i.ident.to_string()),
        syn::Pat::Lit(l) => Some(l.lit.to_token_stream().to_string()),
        syn::Pat::Path(p) => Some(path_text(&p.path)),
        syn::Pat::Struct(s) => Some(path_text(&s.path)),
        syn::Pat::TupleStruct(t) => Some(path_text(&t.path)),
        _ => None,
    }
}

/// A `proptest! { … }` block holds test functions: named after its first one.
fn proptest_entry(item: &syn::ItemMacro, span: proc_macro2::Span) -> Option<Entry> {
    if !item.mac.path.is_ident("proptest") {
        return None;
    }
    let tokens: Vec<String> = item
        .mac
        .tokens
        .clone()
        .into_iter()
        .map(|t| t.to_string())
        .collect();
    let name = tokens
        .windows(2)
        .find(|pair| pair[0] == "fn")
        .map_or_default(|pair| pair[1].clone());
    Some(Entry::new(Group::Fn, name, false, span))
}

/// Whether `expr` gives a value without code that runs: a literal, a name, a closure or a
/// reference to one of them.
fn runs_no_code(expr: &syn::Expr) -> bool {
    match expr {
        syn::Expr::Closure(_) | syn::Expr::Lit(_) | syn::Expr::Path(_) => true,
        syn::Expr::Reference(r) => runs_no_code(&r.expr),
        _ => false,
    }
}

/// The Rust files under `dir`, sorted.
fn rust_files(dir: &Path) -> Vec<String> {
    let entries =
        std::fs::read_dir(dir).unwrap_or_else(|e| panic!("cannot read {}: {e}", dir.display()));
    let mut files = Vec::new();
    for path in entries.flatten().map(|entry| entry.path()) {
        if path.is_dir() {
            files.extend(rust_files(&path));
            continue;
        }
        if path.extension().is_some_and(|e| e == "rs") {
            files.push(path.display().to_string());
        }
    }
    files.sort();
    files
}

fn type_name(ty: &syn::Type) -> String {
    match ty {
        syn::Type::Path(p) => p
            .path
            .segments
            .last()
            .map_or_default(|s| s.ident.to_string()),
        syn::Type::Reference(r) => type_name(&r.elem),
        _ => ty.to_token_stream().to_string(),
    }
}

#[cfg(test)]
mod tests;
