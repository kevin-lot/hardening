//! The Rust rules of the lines `hardening-rule`: `check-rust-rules` reports, `apply-rust-rules` corrects what it can.
//! The two programs take `[--rules=RULE,…] [FILE…]`. By default: all the rules, the files of `crates/`.

// hardening-rule: named-exit
// hardening-rule: no-else
// hardening-rule: no-forced-value
// hardening-rule: no-if-let
// hardening-rule: no-nested-match
// hardening-rule: no-tuple
// hardening-rule: one-import
// hardening-rule: order-rust
// hardening-rule: typed-errors
// hardening-rule: value-objects
// hardening-rule: visible-choice

mod comments;
mod exit;
mod fix;
mod fix_comments;
mod fix_else;
mod fix_order;

use std::collections::HashSet;
use std::env;
use std::fs;
use std::io;
use std::io::Write as _;
use std::mem;
use std::path::Path;
use std::path::PathBuf;
use std::process::ExitCode;
use std::ptr;

use proc_macro2::Delimiter;
use proc_macro2::Span;
use proc_macro2::TokenStream;
use proc_macro2::TokenTree;
use quote::ToTokens as _;
use syn::Arm;
use syn::Pat;
use syn::punctuated::Punctuated;
use syn::spanned::Spanned as _;
use syn::visit;
use syn::visit::Visit;

use crate::comments::long_comments;
use crate::exit::OrError as _;
use crate::exit::OrNone as _;
use crate::fix::FixError;
use crate::fix::fix_source;

/// The message of rule aliases.
const ALIAS: &str = "`type` without a function type: write a `struct`, or the type itself";

/// The message of rule no-else.
const ELSE: &str = "`else`: return early, in a function of its own when the code continues";

/// The message of rule typed-errors.
const GENERAL_ERROR: &str = "general error in a `Result`: write an `enum` with `thiserror`";

/// The types that rule value-objects refuses for an identifier.
const GENERAL_TYPES: [&str; 23] = [
    "OsStr",
    "OsString",
    "Path",
    "PathBuf",
    "String",
    "Url",
    "Uuid",
    "char",
    "f32",
    "f64",
    "i128",
    "i16",
    "i32",
    "i64",
    "i8",
    "isize",
    "str",
    "u128",
    "u16",
    "u32",
    "u64",
    "u8",
    "usize",
];

/// The message of rule no-if-let.
const IF_LET: &str = "`if let`: write a `match` that names each case";

/// The message of rule no-else for a `let … else`.
const LET_ELSE: &str = "`let … else`: write a `match` that names each case";

/// The message of rule no-forced-value.
const LINT_OFF: &str = "`expect_used` or `unwrap_used` is off: write what the code does without the value";

/// The message of rule one-import.
const LIST_OF_IMPORTS: &str = "list of imports: write one `use` for each name";

/// The message of rule visible-choice for a closure.
const LONG_CLOSURE: &str = "`and_then`: write a function in place of this closure";

/// The message of rule no-nested-match.
const NESTED_MATCH: &str = "`match` in the arm of a `match`: write a function";

/// The message of rule visible-choice for a `match`.
const NONE_STAYS_NONE: &str = "`None => None`: write `and_then`, or a function with `.or_none()?`";

/// The option that gives the rules to check.
const RULES_OPTION: &str = "--rules=";

/// The message of rule no-tuple.
const TUPLE: &str = "tuple type: write a `struct` with a name for each field";

/// The message of rule named-exit.
const UNNAMED_EXIT: &str = "`?`: write `.or_error()?` or `.or_none()?`";

/// The exit code when a folder cannot be read: the code of a panic, not the code of a finding.
const UNREADABLE: u8 = 101;

/// The message of rule value-objects.
const UNTYPED_IDENTIFIER: &str = "identifier with a general type: write a `struct` with one private field";

/// The rules to check.
#[derive(Clone, Debug, Eq, PartialEq)]
enum ActiveRules {
    All,
    Listed(Vec<String>),
}

impl ActiveRules {
    fn has(
        &self,
        rule: Rule,
    ) -> bool {
        match self {
            Self::All => return true,
            Self::Listed(slugs) => return slugs.iter().any(|slug| return slug == rule.slug()),
        }
    }

    /// The rules of the option `--rules=` in `arguments`. The list can have rules of other tools.
    fn of_arguments(arguments: &[String]) -> Self {
        match arguments
            .iter()
            .find_map(|argument| return argument.strip_prefix(RULES_OPTION))
        {
            None => return Self::All,
            Some(slugs) => return Self::Listed(slugs.split(',').map(str::to_owned).collect()),
        }
    }
}

/// A file that the fix cannot correct.
#[derive(Debug, thiserror::Error)]
enum FileError {
    #[error("{file}: {source}")]
    Fix { file: String, source: FixError },
    #[error("{file}: cannot read: {source}")]
    Read { file: String, source: io::Error },
    #[error("{file}: cannot write: {source}")]
    Write { file: String, source: io::Error },
}

/// The groups of items in a file. Business order (reason 3): rule order-rust compares them.
#[derive(Clone, Copy, Debug, Eq, Ord, PartialEq, PartialOrd)]
enum Group {
    Mod,
    Use,
    Alias,
    Const,
    Type,
    ForeignImpl,
    Fn,
    Test,
}

/// The kinds of types, in the order of rule order-rust. Business order (reason 3): the checker
/// compares the kinds in this order.
#[derive(Clone, Copy, Debug, Eq, Ord, PartialEq, PartialOrd)]
enum Kind {
    Trait,
    Enum,
    Struct,
    Union,
}

/// The rules that this tool checks.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
enum Rule {
    Aliases,
    NamedExit,
    NoElse,
    NoForcedValue,
    NoIfLet,
    NoNestedMatch,
    NoTuple,
    OneImport,
    OrderRust,
    ShortComments,
    TypedErrors,
    ValueObjects,
    VisibleChoice,
}

impl Rule {
    /// The name of the file of the rule, without `.md`.
    const fn slug(self) -> &'static str {
        match self {
            Self::Aliases => return "aliases",
            Self::NamedExit => return "named-exit",
            Self::NoElse => return "no-else",
            Self::NoForcedValue => return "no-forced-value",
            Self::NoIfLet => return "no-if-let",
            Self::NoNestedMatch => return "no-nested-match",
            Self::NoTuple => return "no-tuple",
            Self::OneImport => return "one-import",
            Self::OrderRust => return "order-rust",
            Self::ShortComments => return "short-comments",
            Self::TypedErrors => return "typed-errors",
            Self::ValueObjects => return "value-objects",
            Self::VisibleChoice => return "visible-choice",
        }
    }
}

/// The sort key of a match arm: integers by value, then the other patterns by text. Business order
/// (reason 3): the comparison reads the fields in this order.
#[derive(Clone, Debug, Eq, Ord, PartialEq, PartialOrd)]
struct ArmKey {
    is_text: bool,
    number: i128,
    text: String,
}

/// The findings in one file.
struct Checker<'rules> {
    active: &'rules ActiveRules,
    file: String,
    findings: Vec<String>,
    /// Whether the visit is in the tests: rule typed-errors accepts a general error there.
    in_test: bool,
    /// Whether the visit is in the `impl` of a trait: the trait chooses the types of its
    /// constants and functions.
    in_trait_impl: bool,
    /// Whether the visit is in the condition of a `while`: rule no-if-let accepts a `while let`.
    in_while: bool,
    /// The lines of the comments `// hardening: keep`.
    kept: HashSet<usize>,
}

impl Checker<'_> {
    /// Reports the arms of a match that are not in order.
    fn check_arms(
        &mut self,
        arms: &[Arm],
    ) {
        let keys = match arm_keys(arms) {
            None => return,
            Some(keys) => keys,
        };
        let [first, second] = match keys
            .array_windows()
            .find(|[first, second]| return first.key > second.key)
        {
            None => return,
            Some(pair) => pair,
        };
        let message = format!(
            "match arm `{}` comes before `{}`",
            second.key.text, first.key.text
        );
        self.report(Rule::OrderRust, second.line, &message);
    }

    /// Reports the attributes in the tokens of a macro that turn off a lint of rule no-forced-value.
    fn check_attributes(
        &mut self,
        tokens: &[TokenTree],
    ) {
        for [before, token] in tokens.array_windows() {
            match token {
                // The `!` is the one of `#![…]`.
                TokenTree::Group(group)
                    if group.delimiter() == Delimiter::Bracket
                        && (is_punct('#', before) || is_punct('!', before))
                        && turns_off_forced_value(group.stream()) =>
                {
                    self.report(
                        Rule::NoForcedValue,
                        line(before.span()),
                        LINT_OFF,
                    );
                }
                TokenTree::Group(_) | TokenTree::Ident(_) | TokenTree::Literal(_) | TokenTree::Punct(_) => {}
            }
        }
    }

    /// Reports each `else` in the tokens of one level of a macro. The `else` of an `if` comes after a
    /// block, and the one of a `let` does not. An `else =>` is an arm of the macro.
    fn check_elses(
        &mut self,
        tokens: &[TokenTree],
    ) {
        for [before, token, after] in tokens.array_windows() {
            if !is_word(token, "else") || is_punct('=', after) {
                continue;
            }
            if is_block(before) {
                self.report(Rule::NoElse, line(token.span()), ELSE);
                continue;
            }
            if is_block(after) {
                self.report(
                    Rule::NoElse,
                    line(token.span()),
                    LET_ELSE,
                );
            }
        }
    }

    /// Reports the first entry of `entries` that is not where the order puts it.
    fn check_entries(
        &mut self,
        entries: &[Entry],
    ) {
        let order = expected_order(entries);
        let (found, wanted) = match entries
            .iter()
            .zip(order)
            .find(|&(found, wanted)| return !ptr::eq(found, wanted))
        {
            None => return,
            Some(pair) => pair,
        };
        let message = format!(
            "{} is out of order: {} comes here",
            found.label(),
            wanted.label()
        );
        self.report(Rule::OrderRust, found.line, &message);
    }

    /// Reports each `?` without its name in the tokens of one level of a macro. A `?` that does not
    /// come after a value is not an exit: `debug!(?value)`, `T: ?Sized` and `$(…)?`.
    fn check_exits(
        &mut self,
        tokens: &[TokenTree],
    ) {
        for (index, token) in tokens.iter().enumerate() {
            let before = tokens.get(..index).unwrap_or_default();
            if is_punct('?', token) && ends_with_value(before) && !ends_with_name(before) {
                self.report(
                    Rule::NamedExit,
                    line(token.span()),
                    UNNAMED_EXIT,
                );
            }
        }
    }

    /// Reports the named fields of `fields` that are not in alphabetical order.
    fn check_fields(
        &mut self,
        fields: &syn::Fields,
    ) {
        let names: Vec<_> = fields
            .iter()
            .filter_map(|field| return field.ident.as_ref())
            .map(Name::of)
            .collect();
        self.check_names(&names, "field");
    }

    /// Reports `ident` when it names an identifier and `ty` is a general type (rule value-objects).
    fn check_identifier(
        &mut self,
        ident: &syn::Ident,
        ty: &syn::Type,
    ) {
        let at = line(ident.span());
        if is_identifier(&ident.to_string()) && is_general(ty) && !self.is_kept(at, at) {
            self.report(
                Rule::ValueObjects,
                at,
                UNTYPED_IDENTIFIER,
            );
        }
    }

    /// Reports names that are not in alphabetical order.
    fn check_names(
        &mut self,
        names: &[Name],
        what: &str,
    ) {
        let [first, second] = match names
            .array_windows()
            .find(|[first, second]| return first.text > second.text)
        {
            None => return,
            Some(pair) => pair,
        };
        let message = format!(
            "{what} `{}` comes before `{}`",
            second.text, first.text
        );
        self.report(Rule::OrderRust, second.line, &message);
    }

    /// Reports the parameter of a function that is an identifier with a general type.
    fn check_parameter(
        &mut self,
        parameter: &syn::PatType,
    ) {
        match parameter.pat.as_ref() {
            Pat::Ident(binding) => self.check_identifier(&binding.ident, &parameter.ty),
            Pat::Const(_)
            | Pat::Guard(_)
            | Pat::Lit(_)
            | Pat::Macro(_)
            | Pat::Or(_)
            | Pat::Paren(_)
            | Pat::Path(_)
            | Pat::Range(_)
            | Pat::Reference(_)
            | Pat::Rest(_)
            | Pat::Slice(_)
            | Pat::Struct(_)
            | Pat::Tuple(_)
            | Pat::TupleStruct(_)
            | Pat::Type(_)
            | Pat::Verbatim(_)
            | Pat::Wild(_)
            | _ => {}
        }
    }

    /// Reports each `else`, each `if let` and each `?` without its name in the tokens of a macro:
    /// `syn` does not parse them.
    fn check_tokens(
        &mut self,
        tokens: TokenStream,
    ) {
        let tokens: Vec<_> = tokens.into_iter().collect();
        self.check_attributes(&tokens);
        self.check_elses(&tokens);
        self.check_exits(&tokens);
        let mut in_if = false;
        for token in tokens {
            match token {
                // The condition ends at its block.
                TokenTree::Group(group) => {
                    in_if = in_if && group.delimiter() != Delimiter::Brace;
                    self.check_tokens(group.stream());
                }
                TokenTree::Ident(ident) if ident == "if" => in_if = true,
                TokenTree::Ident(ident) if ident == "let" && in_if => {
                    self.report(
                        Rule::NoIfLet,
                        line(ident.span()),
                        IF_LET,
                    );
                }
                TokenTree::Ident(_) | TokenTree::Literal(_) | TokenTree::Punct(_) => {}
            }
        }
    }

    /// Notes whether `attrs` keep an item for the tests, and gives the value to put back after it.
    fn enter(
        &mut self,
        attrs: &[syn::Attribute],
    ) -> bool {
        let in_test = self.in_test || is_for_tests(attrs);
        return mem::replace(&mut self.in_test, in_test);
    }

    fn is_kept(
        &self,
        first: usize,
        last: usize,
    ) -> bool {
        return is_kept(&self.kept, first, last);
    }

    /// Reports a finding of an active rule.
    fn report(
        &mut self,
        rule: Rule,
        line: usize,
        message: &str,
    ) {
        if !self.active.has(rule) {
            return;
        }
        self.findings.push(format!(
            "{}:{line}: {message}",
            self.file
        ));
    }
}

impl Visit<'_> for Checker<'_> {
    /// Reports an attribute that turns off a lint of rule no-forced-value.
    fn visit_attribute(
        &mut self,
        i: &syn::Attribute,
    ) {
        if turns_off_forced_value(i.meta.to_token_stream()) {
            self.report(
                Rule::NoForcedValue,
                line(i.span()),
                LINT_OFF,
            );
        }
        visit::visit_attribute(self, i);
    }

    /// The exception of the `while` ends at each block: its body, or a closure in its condition.
    fn visit_block(
        &mut self,
        i: &syn::Block,
    ) {
        let outer = mem::replace(&mut self.in_while, false);
        visit::visit_block(self, i);
        self.in_while = outer;
    }

    /// Reports the `else` of an `if` (rule no-else). The visit finds each `if` of a chain.
    fn visit_expr_if(
        &mut self,
        i: &syn::ExprIf,
    ) {
        match &i.else_branch {
            None => {}
            Some((keyword, _)) => self.report(Rule::NoElse, line(keyword.span), ELSE),
        }
        visit::visit_expr_if(self, i);
    }

    /// Reports an `if let` (rule no-if-let): a `match` names each case.
    fn visit_expr_let(
        &mut self,
        i: &syn::ExprLet,
    ) {
        if !self.in_while {
            self.report(
                Rule::NoIfLet,
                line(i.let_token.span),
                IF_LET,
            );
        }
        visit::visit_expr_let(self, i);
    }

    /// Reports the arms that are not in order, the arms that end with a `match` (rule
    /// no-nested-match) and each `None => None` (rule visible-choice).
    fn visit_expr_match(
        &mut self,
        i: &syn::ExprMatch,
    ) {
        let at = line(i.match_token.span);
        if !self.is_kept(at, at) {
            self.check_arms(&i.arms);
        }
        for arm in &i.arms {
            if ends_with_match(&arm.body) {
                self.report(
                    Rule::NoNestedMatch,
                    line(arm.pat.span()),
                    NESTED_MATCH,
                );
            }
            if is_none_to_none(arm) {
                self.report(
                    Rule::VisibleChoice,
                    line(arm.pat.span()),
                    NONE_STAYS_NONE,
                );
            }
        }
        visit::visit_expr_match(self, i);
    }

    /// Reports the closure of an `and_then` that is not one expression (rule visible-choice).
    fn visit_expr_method_call(
        &mut self,
        i: &syn::ExprMethodCall,
    ) {
        if i.method == "and_then" && i.args.iter().any(is_long_closure) {
            self.report(
                Rule::VisibleChoice,
                line(i.method.span()),
                LONG_CLOSURE,
            );
        }
        visit::visit_expr_method_call(self, i);
    }

    /// Reports the fields of a struct literal that are not in order.
    fn visit_expr_struct(
        &mut self,
        i: &syn::ExprStruct,
    ) {
        let at = line(i.path.span());
        if !self.is_kept(at, at) && has_free_order(i) {
            let names: Vec<_> = i
                .fields
                .iter()
                .filter_map(|field| return member_name(&field.member))
                .collect();
            self.check_names(&names, "field");
        }
        visit::visit_expr_struct(self, i);
    }

    /// Reports a `?` without its name (rule named-exit): the line tells what leaves the function.
    fn visit_expr_try(
        &mut self,
        i: &syn::ExprTry,
    ) {
        let named = matches!(
            i.expr.as_ref(),
            syn::Expr::MethodCall(call) if call.args.is_empty() && is_exit_name(&call.method)
        );
        if !named {
            self.report(
                Rule::NamedExit,
                line(i.question_token.span()),
                UNNAMED_EXIT,
            );
        }
        visit::visit_expr_try(self, i);
    }

    fn visit_expr_while(
        &mut self,
        i: &syn::ExprWhile,
    ) {
        let outer = mem::replace(&mut self.in_while, true);
        self.visit_expr(&i.cond);
        self.in_while = outer;
        self.visit_block(&i.body);
    }

    /// Reports the field of an identifier with a general type (rule value-objects).
    fn visit_field(
        &mut self,
        i: &syn::Field,
    ) {
        match &i.ident {
            None => {}
            Some(ident) => self.check_identifier(ident, &i.ty),
        }
        visit::visit_field(self, i);
    }

    /// Skips a function of a C library: the library chooses the types.
    fn visit_foreign_item_fn(
        &mut self,
        _: &syn::ForeignItemFn,
    ) {
    }

    fn visit_impl_item(
        &mut self,
        i: &syn::ImplItem,
    ) {
        let outer = self.enter(impl_item_attributes(i));
        visit::visit_impl_item(self, i);
        self.in_test = outer;
    }

    /// Skips the type of a constant that a trait asks for (rule no-tuple).
    fn visit_impl_item_const(
        &mut self,
        i: &syn::ImplItemConst,
    ) {
        if self.in_trait_impl {
            self.visit_expr(&i.expr);
            return;
        }
        self.check_identifier(&i.ident, &i.ty);
        visit::visit_impl_item_const(self, i);
    }

    /// Skips the signature of a function that a trait asks for (rule no-tuple).
    fn visit_impl_item_fn(
        &mut self,
        i: &syn::ImplItemFn,
    ) {
        if self.in_trait_impl {
            self.visit_block(&i.block);
            return;
        }
        visit::visit_impl_item_fn(self, i);
    }

    /// Reports a general error that the `impl` of a trait chooses, such as `Err` of `FromStr` (rule
    /// typed-errors).
    fn visit_impl_item_type(
        &mut self,
        i: &syn::ImplItemType,
    ) {
        let at = line(i.span());
        let is_error = i.ident == "Err" || i.ident == "Error";
        if !self.in_test && is_error && is_general_error(&i.ty) && !self.is_kept(at, at) {
            self.report(Rule::TypedErrors, at, GENERAL_ERROR);
        }
        visit::visit_impl_item_type(self, i);
    }

    fn visit_item(
        &mut self,
        i: &syn::Item,
    ) {
        let outer = self.enter(item_attributes(i));
        visit::visit_item(self, i);
        self.in_test = outer;
    }

    fn visit_item_const(
        &mut self,
        i: &syn::ItemConst,
    ) {
        self.check_identifier(&i.ident, &i.ty);
        visit::visit_item_const(self, i);
    }

    fn visit_item_enum(
        &mut self,
        i: &syn::ItemEnum,
    ) {
        if !keeps_order(&i.attrs) && !self.is_kept(line(i.span()), line(i.ident.span())) {
            // A value `A = 1` gives the number of a variant: the variants keep their order.
            if i.variants.iter().all(|variant| return variant.discriminant.is_none()) {
                let names: Vec<_> = i
                    .variants
                    .iter()
                    .map(|variant| return Name::of(&variant.ident))
                    .collect();
                self.check_names(&names, "variant");
            }
            for variant in &i.variants {
                self.check_fields(&variant.fields);
            }
        }
        visit::visit_item_enum(self, i);
    }

    fn visit_item_impl(
        &mut self,
        i: &syn::ItemImpl,
    ) {
        let entries: Vec<_> = i.items.iter().filter_map(Entry::of_impl_item).collect();
        self.check_entries(&entries);
        let outer = mem::replace(
            &mut self.in_trait_impl,
            i.trait_.is_some(),
        );
        visit::visit_item_impl(self, i);
        self.in_trait_impl = outer;
    }

    fn visit_item_mod(
        &mut self,
        i: &syn::ItemMod,
    ) {
        match &i.content {
            None => {}
            Some((_, items)) => {
                let entries: Vec<_> = items.iter().filter_map(Entry::of_item).collect();
                self.check_entries(&entries);
            }
        }
        visit::visit_item_mod(self, i);
    }

    fn visit_item_static(
        &mut self,
        i: &syn::ItemStatic,
    ) {
        self.check_identifier(&i.ident, &i.ty);
        visit::visit_item_static(self, i);
    }

    fn visit_item_struct(
        &mut self,
        i: &syn::ItemStruct,
    ) {
        if !keeps_order(&i.attrs) && !self.is_kept(line(i.span()), line(i.ident.span())) {
            self.check_fields(&i.fields);
        }
        visit::visit_item_struct(self, i);
    }

    /// Reports an alias that does not name a function type (rule aliases): it makes no type.
    // hardening-rule: aliases
    fn visit_item_type(
        &mut self,
        i: &syn::ItemType,
    ) {
        if !is_function_type(&i.ty) {
            self.report(
                Rule::Aliases,
                line(i.ident.span()),
                ALIAS,
            );
        }
        visit::visit_item_type(self, i);
    }

    /// Reports the import of a general error (rule typed-errors): `Result` alone hides that it is the
    /// one of `anyhow`. Reports a list of names (rule one-import): `cargo fmt` keeps one with a comment.
    fn visit_item_use(
        &mut self,
        i: &syn::ItemUse,
    ) {
        let at = line(i.tree.span());
        if has_list(&i.tree) && !skips_format(&i.attrs) && !self.is_kept(line(i.span()), at) {
            self.report(Rule::OneImport, at, LIST_OF_IMPORTS);
        }
        if !self.in_test && imports_general_error(&i.tree) && !self.is_kept(at, at) {
            self.report(Rule::TypedErrors, at, GENERAL_ERROR);
        }
        visit::visit_item_use(self, i);
    }

    /// Reports a `let … else` (rule no-else): a `match` names each case.
    fn visit_local(
        &mut self,
        i: &syn::Local,
    ) {
        if i.init.as_ref().is_some_and(|init| return init.diverge.is_some()) {
            self.report(
                Rule::NoElse,
                line(i.let_token.span),
                LET_ELSE,
            );
        }
        visit::visit_local(self, i);
    }

    fn visit_macro(
        &mut self,
        i: &syn::Macro,
    ) {
        self.check_tokens(i.tokens.clone());
        visit::visit_macro(self, i);
    }

    fn visit_pat_struct(
        &mut self,
        i: &syn::PatStruct,
    ) {
        let names: Vec<_> = i
            .fields
            .iter()
            .filter_map(|field| return member_name(&field.member))
            .collect();
        self.check_names(&names, "field");
        visit::visit_pat_struct(self, i);
    }

    /// Reports the parameters and the name of a function that are identifiers with a general type (rule
    /// value-objects).
    fn visit_signature(
        &mut self,
        i: &syn::Signature,
    ) {
        for input in &i.inputs {
            match input {
                syn::FnArg::Receiver(_) => {}
                syn::FnArg::Typed(typed) => self.check_parameter(typed),
            }
        }
        match &i.output {
            syn::ReturnType::Default => {}
            syn::ReturnType::Type(_, ty) => self.check_identifier(&i.ident, ty),
        }
        visit::visit_signature(self, i);
    }

    fn visit_trait_item(
        &mut self,
        i: &syn::TraitItem,
    ) {
        let outer = self.enter(trait_item_attributes(i));
        visit::visit_trait_item(self, i);
        self.in_test = outer;
    }

    fn visit_trait_item_const(
        &mut self,
        i: &syn::TraitItemConst,
    ) {
        self.check_identifier(&i.ident, &i.ty);
        visit::visit_trait_item_const(self, i);
    }

    /// Reports a `Result` with a general error, and `anyhow::Result` (rule typed-errors).
    fn visit_type_path(
        &mut self,
        i: &syn::TypePath,
    ) {
        let at = line(i.span());
        if !self.in_test && is_general_result(i) && !self.is_kept(at, at) {
            self.report(Rule::TypedErrors, at, GENERAL_ERROR);
        }
        visit::visit_type_path(self, i);
    }

    /// Reports a tuple type (rule no-tuple). The unit type `()` is not a group of values.
    fn visit_type_tuple(
        &mut self,
        i: &syn::TypeTuple,
    ) {
        if !i.elems.is_empty() {
            self.report(Rule::NoTuple, line(i.span()), TUPLE);
        }
        visit::visit_type_tuple(self, i);
    }
}

/// One item, as the order sees it.
#[derive(Clone, Debug)]
struct Entry {
    group: Group,
    /// For an `impl` block: the name of its type.
    impl_of: Option<String>,
    /// For a type: its kind.
    kind: Option<Kind>,
    line: usize,
    name: String,
    public: bool,
    /// For an `impl` block: its trait (empty for the inherent one).
    trait_name: String,
}

impl Entry {
    fn label(&self) -> String {
        match (&self.impl_of, self.trait_name.as_str()) {
            (Some(of), "") => return format!("`impl {of}` (line {})", self.line),
            (Some(of), name) => {
                return format!(
                    "`impl {name} for {of}` (line {})",
                    self.line
                );
            }
            (None, _) => return format!("`{}` (line {})", self.name, self.line),
        }
    }

    fn new(
        group: Group,
        name: String,
        public: bool,
        span: Span,
    ) -> Self {
        return Self {
            group,
            impl_of: None,
            kind: None,
            line: line(span),
            name,
            public,
            trait_name: String::new(),
        };
    }

    fn of_impl_item(item: &syn::ImplItem) -> Option<Self> {
        let (group, ident, vis) = match item {
            syn::ImplItem::Const(item) => (Group::Const, &item.ident, &item.vis),
            syn::ImplItem::Fn(item) => (Group::Fn, &item.sig.ident, &item.vis),
            syn::ImplItem::Type(item) => (Group::Alias, &item.ident, &item.vis),
            syn::ImplItem::Macro(_) | syn::ImplItem::Verbatim(_) | _ => return None,
        };
        return Some(Self::new(
            group,
            ident.to_string(),
            is_public(vis),
            ident.span(),
        ));
    }

    fn of_item(item: &syn::Item) -> Option<Self> {
        let span = item.span();
        let entry = |group, ident: &syn::Ident, vis| {
            return Self::new(
                group,
                ident.to_string(),
                is_public(vis),
                span,
            );
        };
        let type_entry = |kind, ident: &syn::Ident, vis| {
            return Self {
                kind: Some(kind),
                ..entry(Group::Type, ident, vis)
            };
        };
        return Some(match item {
            syn::Item::Const(item) => entry(Group::Const, &item.ident, &item.vis),
            syn::Item::Enum(item) => type_entry(Kind::Enum, &item.ident, &item.vis),
            syn::Item::ExternCrate(item) => entry(Group::Use, &item.ident, &item.vis),
            syn::Item::Fn(item) => entry(Group::Fn, &item.sig.ident, &item.vis),
            syn::Item::Impl(item) => {
                let name = type_name(&item.self_ty);
                Self {
                    group: Group::ForeignImpl,
                    impl_of: Some(name.clone()),
                    kind: None,
                    line: line(span),
                    name,
                    public: false,
                    trait_name: item
                        .trait_
                        .as_ref()
                        .map_or_default(|implemented| return path_text(&implemented.0)),
                }
            }
            syn::Item::Macro(item) => return proptest_entry(item, span),
            syn::Item::Mod(item) if is_test_module(item) => entry(Group::Test, &item.ident, &item.vis),
            syn::Item::Mod(item) => entry(Group::Mod, &item.ident, &item.vis),
            syn::Item::Static(item) => entry(Group::Const, &item.ident, &item.vis),
            syn::Item::Struct(item) => type_entry(Kind::Struct, &item.ident, &item.vis),
            syn::Item::Trait(item) => type_entry(Kind::Trait, &item.ident, &item.vis),
            syn::Item::Type(item) => entry(Group::Alias, &item.ident, &item.vis),
            syn::Item::Union(item) => type_entry(Kind::Union, &item.ident, &item.vis),
            // `use` keeps the order of rustfmt: an empty name.
            syn::Item::Use(item) => Self::new(
                Group::Use,
                String::new(),
                is_public(&item.vis),
                span,
            ),
            syn::Item::ForeignMod(_) | syn::Item::TraitAlias(_) | syn::Item::Verbatim(_) | _ => {
                return None;
            }
        });
    }
}

/// A folder that cannot be read.
#[derive(Debug, thiserror::Error)]
#[error("cannot read {}: {source}", .dir.display())]
struct FolderError {
    dir: PathBuf,
    source: io::Error,
}

/// An arm of a match, with its sort key.
struct KeyedArm {
    key: ArmKey,
    line: usize,
}

/// A name in the code, and its line.
struct Name {
    line: usize,
    text: String,
}

impl Name {
    fn of(ident: &syn::Ident) -> Self {
        return Self {
            line: line(ident.span()),
            text: ident.to_string(),
        };
    }
}

/// Corrects the files of the command line.
pub fn apply_rust_rules() -> ExitCode {
    return run(fix_files);
}

/// Reports the findings in the files of the command line.
pub fn check_rust_rules() -> ExitCode {
    return run(check_files);
}

fn arm_key(head: &str) -> ArmKey {
    // The value of `10_u8`, `1_000` and `0x10` too.
    let number = syn::parse_str::<syn::LitInt>(head).and_then(|literal| return literal.base10_parse());
    match number {
        Err(_) => {
            return ArmKey {
                is_text: true,
                number: 0,
                text: head.trim_matches('"').to_owned(),
            };
        }
        Ok(number) => {
            return ArmKey {
                is_text: false,
                number,
                text: head.to_owned(),
            };
        }
    }
}

/// The sort keys of the arms of a match, or none when the arms can overlap: a guard, a binding
/// with `@`, a tuple, a slice, a range or a reference. A last catch-all arm is not sorted.
fn arm_keys(arms: &[Arm]) -> Option<Vec<KeyedArm>> {
    let mut arms: Vec<_> = arms.iter().collect();
    if arms.last().is_some_and(|arm| return is_catch_all(&arm.pat)) {
        arms.pop();
    }
    if arms.len() < 2 || arms.iter().any(|arm| matches!(arm.pat, Pat::Guard(_))) {
        return None;
    }
    let mut seen = HashSet::new();
    let mut keys = Vec::new();
    for arm in arms {
        let heads = pattern_heads(&arm.pat).or_none()?;
        let key = arm_key(heads.first().or_none()?);
        if !heads.into_iter().all(|head| return seen.insert(head)) {
            return None;
        }
        keys.push(KeyedArm {
            key,
            line: line(arm.pat.span()),
        });
    }
    return Some(keys);
}

/// The findings in `file`. A file that cannot be read is a finding: the tool did not check it.
fn check_file(
    file: &str,
    active: &ActiveRules,
) -> Vec<String> {
    match fs::read_to_string(file) {
        Err(error) => return vec![format!("{file}: cannot read: {error}")],
        Ok(source) => return check_source(file, &source, active),
    }
}

fn check_files(
    files: &[String],
    active: &ActiveRules,
) -> ExitCode {
    let mut findings = Vec::new();
    for file in files {
        findings.extend(check_file(file, active));
    }
    for finding in &findings {
        print_error(finding);
    }
    if findings.is_empty() {
        return ExitCode::SUCCESS;
    }
    print_error(&format!(
        "{} finding(s): see prompts-export/apply-guidelines-generated/rules/",
        findings.len()
    ));
    return ExitCode::FAILURE;
}

/// The findings in `source`, read from `file`.
fn check_source(
    file: &str,
    source: &str,
    active: &ActiveRules,
) -> Vec<String> {
    let mut checker = Checker {
        active,
        file: file.to_owned(),
        findings: Vec::new(),
        in_test: is_test_file(file),
        in_trait_impl: false,
        in_while: false,
        kept: kept_lines(source),
    };
    let syntax = match syn::parse_file(source) {
        Err(error) => {
            return vec![format!(
                "{file}:{}: cannot parse: {error}",
                line(error.span())
            )];
        }
        Ok(syntax) => syntax,
    };
    let entries: Vec<_> = syntax.items.iter().filter_map(Entry::of_item).collect();
    checker.check_entries(&entries);
    checker.visit_file(&syntax);
    for comment in long_comments(source, syntax.to_token_stream()) {
        checker.report(
            Rule::ShortComments,
            comment.line(),
            &comment.message(),
        );
    }
    return checker.findings;
}

/// Whether the last thing that `expr` runs is a `match`.
fn ends_with_match(expr: &syn::Expr) -> bool {
    return matches!(expr, syn::Expr::Match(_))
        || matches!(expr, syn::Expr::Block(block) if block.block.stmts.last().is_some_and(
            |last| return matches!(last, syn::Stmt::Expr(value, _) if ends_with_match(value)),
        ))
        || matches!(expr, syn::Expr::Paren(group) if ends_with_match(&group.expr))
        || matches!(expr, syn::Expr::Return(exit)
            if exit.expr.as_deref().is_some_and(ends_with_match));
}

/// Whether the tokens end with the name of an exit: `.or_error()` or `.or_none()`.
fn ends_with_name(tokens: &[TokenTree]) -> bool {
    match tokens {
        [
            ..,
            dot,
            TokenTree::Ident(name),
            TokenTree::Group(arguments),
        ] => {
            return is_punct('.', dot) && is_exit_name(name) && arguments.stream().is_empty();
        }
        _ => return false,
    }
}

/// Whether the tokens end with a value, that a `?` can follow. The group of `$(…)?` is a repetition,
/// and `impl ?Sized` is a bound.
fn ends_with_value(tokens: &[TokenTree]) -> bool {
    match tokens {
        [.., before, TokenTree::Group(_)] => return !is_punct('$', before),
        [.., TokenTree::Ident(word)] => return word != "dyn" && word != "impl",
        [
            ..,
            TokenTree::Group(_) | TokenTree::Literal(_),
        ] => return true,
        [.., last] => return is_punct('?', last),
        [] => return false,
    }
}

/// The entries in the order: groups, then public first, then kinds, then names. Each `impl`
/// of a type of the same list comes right after it, the inherent one first.
fn expected_order(entries: &[Entry]) -> Vec<&Entry> {
    let types: HashSet<&str> = entries
        .iter()
        .filter(|entry| return entry.group == Group::Type)
        .map(|entry| return entry.name.as_str())
        .collect();
    let (attached, mut main) = entries.iter().partition::<Vec<&Entry>, _>(|entry| {
        return entry.impl_of.as_deref().is_some_and(|of| return types.contains(of));
    });
    main.sort_by_cached_key(|entry| {
        return (
            entry.group,
            !entry.public,
            entry.kind,
            entry.name.clone(),
            entry.trait_name.clone(),
        );
    });
    let mut order = Vec::new();
    for entry in main {
        order.push(entry);
        if entry.group != Group::Type {
            continue;
        }
        let mut impls: Vec<&Entry> = attached
            .iter()
            .copied()
            .filter(|block| return block.impl_of.as_ref() == Some(&entry.name))
            .collect();
        impls.sort_by_key(|block| return block.trait_name.as_str());
        order.extend(impls);
    }
    return order;
}

/// Corrects `file`, and gives whether it changed.
fn fix_file(
    file: &str,
    active: &ActiveRules,
) -> Result<bool, FileError> {
    let old = fs::read_to_string(file)
        .map_err(|source| {
            return FileError::Read {
                file: file.to_owned(),
                source,
            };
        })
        .or_error()?;
    let new = fix_source(&old, active)
        .map_err(|source| {
            return FileError::Fix {
                file: file.to_owned(),
                source,
            };
        })
        .or_error()?;
    if new == old {
        return Ok(false);
    }
    fs::write(file, new)
        .map_err(|source| {
            return FileError::Write {
                file: file.to_owned(),
                source,
            };
        })
        .or_error()?;
    return Ok(true);
}

/// Corrects `files`. An error does not stop the other files.
fn fix_files(
    files: &[String],
    active: &ActiveRules,
) -> ExitCode {
    let mut code = ExitCode::SUCCESS;
    for file in files {
        match fix_file(file, active) {
            Err(error) => {
                print_error(&error.to_string());
                code = ExitCode::from(UNREADABLE);
            }
            Ok(true) => print_error(&format!("{file}: corrected")),
            Ok(false) => {}
        }
    }
    return code;
}

/// Whether the fields of a struct literal can move. Rust runs the values in the order of the text: a
/// literal with a value that runs code keeps its order.
fn has_free_order(literal: &syn::ExprStruct) -> bool {
    return literal.fields.iter().all(|field| return runs_no_code(&field.expr));
}

/// Whether `tree` has a list `{ … }`, also of one name: `cargo fmt` writes `{self}`.
fn has_list(tree: &syn::UseTree) -> bool {
    match tree {
        syn::UseTree::Glob(_) | syn::UseTree::Name(_) | syn::UseTree::Rename(_) => return false,
        syn::UseTree::Group(_) => return true,
        syn::UseTree::Path(path) => return has_list(&path.tree),
    }
}

fn impl_item_attributes(item: &syn::ImplItem) -> &[syn::Attribute] {
    match item {
        syn::ImplItem::Const(item) => return &item.attrs,
        syn::ImplItem::Fn(item) => return &item.attrs,
        syn::ImplItem::Macro(item) => return &item.attrs,
        syn::ImplItem::Type(item) => return &item.attrs,
        syn::ImplItem::Verbatim(_) | _ => return &[],
    }
}

/// Whether `tree` imports `Error` or `Result` of `anyhow`.
fn imports_general_error(tree: &syn::UseTree) -> bool {
    match tree {
        syn::UseTree::Glob(_) | syn::UseTree::Name(_) | syn::UseTree::Rename(_) => return false,
        syn::UseTree::Group(group) => return group.items.iter().any(imports_general_error),
        syn::UseTree::Path(path) => {
            return path.ident == "anyhow" && takes_general_error(&path.tree);
        }
    }
}

/// Whether `token` is a block `{ … }`.
fn is_block(token: &TokenTree) -> bool {
    return matches!(token, TokenTree::Group(group) if group.delimiter() == Delimiter::Brace);
}

fn is_catch_all(pat: &Pat) -> bool {
    return matches!(pat, Pat::Wild(_))
        || matches!(pat, Pat::Ident(binding) if binding.subpat.is_none()
            && binding
                .ident
                .to_string()
                .starts_with(|letter: char| return letter.is_lowercase() || letter == '_'));
}

/// The methods of rule named-exit, on a `Result` and on an `Option`.
fn is_exit_name(name: &syn::Ident) -> bool {
    return name == "or_error" || name == "or_none";
}

/// Whether `attrs` keep the code for the tests: `#[test]`, `#[tokio::test]` or `#[cfg(test)]`.
fn is_for_tests(attrs: &[syn::Attribute]) -> bool {
    return attrs.iter().any(|attr| {
        let is_test = attr
            .path()
            .segments
            .last()
            .is_some_and(|segment| return segment.ident == "test");
        return is_test
            || attr.path().is_ident("cfg")
                && attr
                    .parse_args::<syn::Meta>()
                    .is_ok_and(|predicate| return needs_test(&predicate));
    });
}

/// Whether `bound` is `Fn`, `FnMut` or `FnOnce`.
fn is_function_trait(bound: &syn::TypeParamBound) -> bool {
    return matches!(bound, syn::TypeParamBound::Trait(bound)
    if bound.path.segments.last().is_some_and(|segment| {
        return ["Fn", "FnMut", "FnOnce"].iter().any(|name| return segment.ident == name);
    }));
}

/// Whether `ty` is a `fn(…)` or a `dyn Fn(…)`, also behind a reference or a smart pointer.
fn is_function_type(ty: &syn::Type) -> bool {
    return matches!(ty, syn::Type::FnPtr(_))
        || matches!(ty, syn::Type::Paren(inner) if is_function_type(&inner.elem))
        || matches!(ty, syn::Type::Path(path) if pointed_type(path).is_some_and(is_function_type))
        || matches!(ty, syn::Type::Reference(inner) if is_function_type(&inner.elem))
        || matches!(ty, syn::Type::TraitObject(object)
            if object.bounds.iter().any(is_function_trait));
}

/// Whether `ty` is a type that any value of its kind can have: a number, a text or a path, also behind a
/// reference, an `Option` or a smart pointer.
fn is_general(ty: &syn::Type) -> bool {
    return matches!(ty, syn::Type::Path(path)
        if GENERAL_TYPES.contains(&type_name(ty).as_str())
            || wrapped_type(path).is_some_and(is_general))
        || matches!(ty, syn::Type::Reference(inner) if is_general(&inner.elem));
}

/// Whether `ty` is an error that tells nothing to the compiler: a text, a `Box<dyn Error>` or an
/// `anyhow::Error`.
fn is_general_error(ty: &syn::Type) -> bool {
    return matches!(ty, syn::Type::Path(path)
        if matches!(type_name(ty).as_str(), "String" | "str")
            || path_text(&path.path) == "anyhow::Error"
            || wrapped_type(path).is_some_and(is_general_error))
        || matches!(ty, syn::Type::Reference(inner) if is_general_error(&inner.elem))
        || matches!(ty, syn::Type::TraitObject(object)
            if object.to_token_stream().to_string().contains("Error"));
}

/// Whether `path` is a `Result` whose error is general.
fn is_general_result(path: &syn::TypePath) -> bool {
    let segment = match path.path.segments.last() {
        None => return false,
        Some(segment) => segment,
    };
    if segment.ident != "Result" {
        return false;
    }
    return path_text(&path.path).starts_with("anyhow::")
        || type_arguments(segment)
            .get(1)
            .is_some_and(|error| return is_general_error(error));
}

/// Whether `name` names an identifier: `id`, `podcast_id` or `PODCAST_ID`.
fn is_identifier(name: &str) -> bool {
    let name = name.to_lowercase();
    return name == "id" || name.ends_with("_id");
}

/// Whether a line of `kept` is just above one of the lines from `first` to `last`.
fn is_kept(
    kept: &HashSet<usize>,
    first: usize,
    last: usize,
) -> bool {
    return (first..=last).any(|at| return kept.contains(&at.saturating_sub(1)));
}

/// Whether `expr` is a closure with a `match` at its end or with more than one statement.
fn is_long_closure(expr: &syn::Expr) -> bool {
    return matches!(expr, syn::Expr::Closure(closure) if ends_with_match(&closure.body)
        || matches!(closure.body.as_ref(), syn::Expr::Block(block) if block.block.stmts.len() > 1));
}

/// Whether `arm` is `None => None`.
fn is_none_to_none(arm: &Arm) -> bool {
    return arm.pat.to_token_stream().to_string() == "None" && arm.body.to_token_stream().to_string() == "None";
}

const fn is_public(vis: &syn::Visibility) -> bool {
    return !matches!(vis, syn::Visibility::Inherited);
}

/// Whether `token` is the sign `sign`.
fn is_punct(
    sign: char,
    token: &TokenTree,
) -> bool {
    return matches!(token, TokenTree::Punct(punct) if punct.as_char() == sign);
}

/// Whether `file` has only tests: a file of a folder `tests`, or a module `tests.rs`.
fn is_test_file(file: &str) -> bool {
    let path = Path::new(file);
    return path.file_stem().is_some_and(|stem| return stem == "tests")
        || path
            .components()
            .any(|component| return component.as_os_str() == "tests");
}

fn is_test_module(module: &syn::ItemMod) -> bool {
    return module.ident == "tests"
        && module.attrs.iter().any(|attr| {
            return attr.path().is_ident("cfg") && attr.meta.to_token_stream().to_string().contains("test");
        });
}

/// Whether `token` is the word `word`.
fn is_word(
    token: &TokenTree,
    word: &str,
) -> bool {
    return matches!(token, TokenTree::Ident(ident) if ident == word);
}

fn item_attributes(item: &syn::Item) -> &[syn::Attribute] {
    match item {
        syn::Item::Const(item) => return &item.attrs,
        syn::Item::Enum(item) => return &item.attrs,
        syn::Item::ExternCrate(item) => return &item.attrs,
        syn::Item::Fn(item) => return &item.attrs,
        syn::Item::ForeignMod(item) => return &item.attrs,
        syn::Item::Impl(item) => return &item.attrs,
        syn::Item::Macro(item) => return &item.attrs,
        syn::Item::Mod(item) => return &item.attrs,
        syn::Item::Static(item) => return &item.attrs,
        syn::Item::Struct(item) => return &item.attrs,
        syn::Item::Trait(item) => return &item.attrs,
        syn::Item::TraitAlias(item) => return &item.attrs,
        syn::Item::Type(item) => return &item.attrs,
        syn::Item::Union(item) => return &item.attrs,
        syn::Item::Use(item) => return &item.attrs,
        syn::Item::Verbatim(_) | _ => return &[],
    }
}

/// Whether the order of the fields or of the variants of a type with `attrs` has a meaning: for the
/// layout in memory (`#[repr]`), a comparison (`Ord`) or serde. A `cfg_attr` can give each of them.
fn keeps_order(attrs: &[syn::Attribute]) -> bool {
    const KINDS: [&str; 3] = ["cfg_attr", "derive", "repr"];
    const ORDERED: [&str; 5] = [
        "Deserialize",
        "Ord",
        "PartialOrd",
        "Serialize",
        "repr",
    ];
    return attrs.iter().any(|attr| {
        return KINDS.iter().any(|kind| return attr.path().is_ident(kind))
            && attr
                .meta
                .to_token_stream()
                .to_string()
                .split(|letter: char| return !letter.is_alphanumeric() && letter != '_')
                .any(|word| return ORDERED.contains(&word));
    });
}

/// The lines of the comments `// hardening: keep`.
fn kept_lines(source: &str) -> HashSet<usize> {
    return source
        .lines()
        .zip(1_usize..)
        .filter(|(text, _)| return text.trim_start().starts_with("// hardening: keep"))
        .map(|(_, at)| return at)
        .collect();
}

fn line(span: Span) -> usize {
    return span.start().line;
}

fn member_name(member: &syn::Member) -> Option<Name> {
    match member {
        syn::Member::Named(ident) => return Some(Name::of(ident)),
        syn::Member::Unnamed(_) => return None,
    }
}

/// Whether the `cfg` with `predicate` is true only in the tests: `test`, or an `all(…)` that has it.
fn needs_test(predicate: &syn::Meta) -> bool {
    match predicate {
        syn::Meta::List(list) => {
            return list.path.is_ident("all")
                && list
                    .parse_args_with(Punctuated::<syn::Meta, syn::Token![,]>::parse_terminated)
                    .is_ok_and(|inner| return inner.iter().any(needs_test));
        }
        syn::Meta::NameValue(_) => return false,
        syn::Meta::Path(path) => return path.is_ident("test"),
    }
}

fn path_text(path: &syn::Path) -> String {
    return path.to_token_stream().to_string().replace(' ', "");
}

/// The head of a simple pattern: its path or its literal.
fn pattern_head(pat: &Pat) -> Option<String> {
    if is_catch_all(pat) {
        return None;
    }
    match pat {
        Pat::Ident(binding) if binding.subpat.is_none() => return Some(binding.ident.to_string()),
        Pat::Lit(literal) => return Some(literal.lit.to_token_stream().to_string()),
        Pat::Path(constant) => return Some(path_text(&constant.path)),
        Pat::Struct(fields) => return Some(path_text(&fields.path)),
        Pat::TupleStruct(tuple) => return Some(path_text(&tuple.path)),
        Pat::Const(_)
        | Pat::Guard(_)
        | Pat::Ident(_)
        | Pat::Macro(_)
        | Pat::Or(_)
        | Pat::Paren(_)
        | Pat::Range(_)
        | Pat::Reference(_)
        | Pat::Rest(_)
        | Pat::Slice(_)
        | Pat::Tuple(_)
        | Pat::Type(_)
        | Pat::Verbatim(_)
        | Pat::Wild(_)
        | _ => return None,
    }
}

/// The heads of the cases of an arm, or none when one case is not simple.
fn pattern_heads(pat: &Pat) -> Option<Vec<String>> {
    match pat {
        Pat::Or(or) => return or.cases.iter().map(pattern_head).collect(),
        Pat::Const(_)
        | Pat::Guard(_)
        | Pat::Ident(_)
        | Pat::Lit(_)
        | Pat::Macro(_)
        | Pat::Paren(_)
        | Pat::Path(_)
        | Pat::Range(_)
        | Pat::Reference(_)
        | Pat::Rest(_)
        | Pat::Slice(_)
        | Pat::Struct(_)
        | Pat::Tuple(_)
        | Pat::TupleStruct(_)
        | Pat::Type(_)
        | Pat::Verbatim(_)
        | Pat::Wild(_)
        | _ => return pattern_head(pat).map(|head| return vec![head]),
    }
}

/// The type in a `Box`, an `Rc` or an `Arc`.
fn pointed_type(path: &syn::TypePath) -> Option<&syn::Type> {
    return type_inside(&["Arc", "Box", "Rc"], path);
}

fn print_error(message: &str) {
    // A closed stderr has no reader, and the exit code gives the result.
    writeln!(io::stderr(), "{message}").unwrap_or_default();
}

/// A `proptest! { … }` block holds test functions: named after its first one.
fn proptest_entry(
    item: &syn::ItemMacro,
    span: Span,
) -> Option<Entry> {
    if !item.mac.path.is_ident("proptest") {
        return None;
    }
    let tokens: Vec<String> = item
        .mac
        .tokens
        .clone()
        .into_iter()
        .map(|token| return token.to_string())
        .collect();
    let name = tokens
        .array_windows()
        .find(|[keyword, _]| return keyword == "fn")
        .map_or_default(|[_, name]| return name.clone());
    return Some(Entry::new(Group::Fn, name, false, span));
}

/// Runs `action` on the files and with the rules of the command line.
fn run(action: fn(&[String], &ActiveRules) -> ExitCode) -> ExitCode {
    let mut files: Vec<String> = env::args().skip(1).collect();
    let active = ActiveRules::of_arguments(&files);
    files.retain(|file| return !file.starts_with(RULES_OPTION));
    if files.is_empty() {
        files = match rust_files(Path::new("crates")) {
            Err(error) => {
                print_error(&error.to_string());
                return ExitCode::from(UNREADABLE);
            }
            Ok(found) => found,
        };
        // An empty list would check nothing: stop instead.
        assert!(
            !files.is_empty(),
            "no Rust file under crates/: run from the workspace"
        );
    }
    return action(&files, &active);
}

/// Whether `expr` gives a value without code that runs: a literal, a name, a closure or a
/// reference to one of them.
fn runs_no_code(expr: &syn::Expr) -> bool {
    return matches!(
        expr,
        syn::Expr::Closure(_) | syn::Expr::Lit(_) | syn::Expr::Path(_)
    ) || matches!(expr, syn::Expr::Reference(reference) if runs_no_code(&reference.expr));
}

/// The Rust files under `dir`, sorted.
fn rust_files(dir: &Path) -> Result<Vec<String>, FolderError> {
    let entries: Vec<_> = fs::read_dir(dir)
        .and_then(|entries| return entries.collect())
        .map_err(|source| {
            return FolderError {
                dir: dir.to_owned(),
                source,
            };
        })
        .or_error()?;
    let mut files = Vec::new();
    for path in entries.iter().map(fs::DirEntry::path) {
        if path.is_dir() {
            files.extend(rust_files(&path).or_error()?);
            continue;
        }
        if path.extension().is_some_and(|extension| return extension == "rs") {
            files.push(path.display().to_string());
        }
    }
    files.sort();
    return Ok(files);
}

/// Whether `attrs` have `#[rustfmt::skip]`.
fn skips_format(attrs: &[syn::Attribute]) -> bool {
    return attrs
        .iter()
        .any(|attr| return path_text(attr.path()) == "rustfmt::skip");
}

/// Whether `tree`, an import of `anyhow`, takes its `Error` or its `Result`.
fn takes_general_error(tree: &syn::UseTree) -> bool {
    match tree {
        syn::UseTree::Glob(_) => return true,
        syn::UseTree::Group(group) => return group.items.iter().any(takes_general_error),
        syn::UseTree::Name(name) => return name.ident == "Error" || name.ident == "Result",
        syn::UseTree::Path(_) => return false,
        syn::UseTree::Rename(rename) => return rename.ident == "Error" || rename.ident == "Result",
    }
}

fn trait_item_attributes(item: &syn::TraitItem) -> &[syn::Attribute] {
    match item {
        syn::TraitItem::Const(item) => return &item.attrs,
        syn::TraitItem::Fn(item) => return &item.attrs,
        syn::TraitItem::Macro(item) => return &item.attrs,
        syn::TraitItem::Type(item) => return &item.attrs,
        syn::TraitItem::Verbatim(_) | _ => return &[],
    }
}

/// Whether an attribute with `tokens` lowers a lint of rule no-forced-value. The group `restriction`
/// has these lints.
fn turns_off_forced_value(tokens: TokenStream) -> bool {
    const KINDS: [&str; 4] = ["allow", "cfg_attr", "expect", "warn"];
    const LINTS: [&str; 3] = [
        "clippy::expect_used",
        "clippy::restriction",
        "clippy::unwrap_used",
    ];
    let text = tokens.to_string().replace(' ', "");
    return tokens
        .into_iter()
        .next()
        .is_some_and(|first| return KINDS.iter().any(|kind| return is_word(&first, kind)))
        && LINTS.iter().any(|lint| return text.contains(lint));
}

const fn type_argument(argument: &syn::GenericArgument) -> Option<&syn::Type> {
    match argument {
        syn::GenericArgument::Type(ty) => return Some(ty),
        syn::GenericArgument::AssocConst(_)
        | syn::GenericArgument::AssocType(_)
        | syn::GenericArgument::Const(_)
        | syn::GenericArgument::Constraint(_)
        | syn::GenericArgument::Lifetime(_)
        | _ => return None,
    }
}

/// The types in the `<…>` of `segment`.
fn type_arguments(segment: &syn::PathSegment) -> Vec<&syn::Type> {
    match &segment.arguments {
        syn::PathArguments::AngleBracketed(arguments) => {
            return arguments.args.iter().filter_map(type_argument).collect();
        }
        syn::PathArguments::None | syn::PathArguments::Parenthesized(_) => return Vec::new(),
    }
}

/// The first type in the `<…>` of `path`, when its name is one of `names`.
fn type_inside<'path>(
    names: &[&str],
    path: &'path syn::TypePath,
) -> Option<&'path syn::Type> {
    let segment = path.path.segments.last().or_none()?;
    if !names.iter().any(|name| return segment.ident == name) {
        return None;
    }
    return type_arguments(segment).first().copied();
}

fn type_name(ty: &syn::Type) -> String {
    match ty {
        syn::Type::Path(named) => {
            return named
                .path
                .segments
                .last()
                .map_or_default(|segment| return segment.ident.to_string());
        }
        syn::Type::Reference(reference) => return type_name(&reference.elem),
        syn::Type::Array(_)
        | syn::Type::FnPtr(_)
        | syn::Type::Group(_)
        | syn::Type::ImplTrait(_)
        | syn::Type::Infer(_)
        | syn::Type::Macro(_)
        | syn::Type::Never(_)
        | syn::Type::Paren(_)
        | syn::Type::Ptr(_)
        | syn::Type::Slice(_)
        | syn::Type::TraitObject(_)
        | syn::Type::Tuple(_)
        | syn::Type::Verbatim(_)
        | _ => return ty.to_token_stream().to_string(),
    }
}

/// The type in an `Option`, a `Cow` or a smart pointer.
fn wrapped_type(path: &syn::TypePath) -> Option<&syn::Type> {
    return type_inside(
        &["Arc", "Box", "Cow", "Option", "Rc"],
        path,
    );
}

#[cfg(test)]
mod tests;
