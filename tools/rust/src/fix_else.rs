//! Removes the `else` of an `if` that leaves early, or that ends a function or a loop.

// hardening-rule: no-else

use syn::spanned::Spanned as _;
use syn::visit;
use syn::visit::Visit;

use crate::exit::OrNone as _;
use crate::fix::Edit;

/// The macros that never give a value: the code after them does not run.
const STOPS: [&str; 4] = [
    "panic",
    "todo",
    "unimplemented",
    "unreachable",
];

/// What a branch does at its end, in place of the jump over the `else`.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
enum Exit {
    /// The next turn of the loop.
    Continue,
    /// The end of a function without a value.
    Return,
    /// The end of a function with a value: the one of the branch.
    Value,
}

/// The expressions that the fix knows.
enum Shape<'code> {
    Block(&'code syn::ExprBlock),
    /// A loop or another expression that ends with a `}`: it needs no `;`.
    Braces,
    If(&'code syn::ExprIf),
    /// A `break`, a `continue`, a `return` or a macro that stops.
    Leaves,
    Match(&'code syn::ExprMatch),
    Other,
}

/// The edits that remove the `else`.
struct ElseFixer<'source> {
    edits: Vec<Edit>,
    source: &'source str,
}

impl<'source> ElseFixer<'source> {
    /// The text in the braces of `block`, with `exit` at its end. None when the block cannot have it.
    fn closed(
        &self,
        block: &syn::Block,
        exit: Exit,
    ) -> Option<String> {
        if leaves(block) {
            return Some(self.inner(block).to_owned());
        }
        let last = block.stmts.last();
        match exit {
            Exit::Continue => return self.with_word(block, "continue"),
            Exit::Return => return self.with_word(block, "return"),
            Exit::Value => return self.with_value(block, last.or_none()?),
        }
    }

    /// Goes on in the blocks of an `if` or of a `match`.
    fn fix_branches(
        &mut self,
        expr: &syn::Expr,
        exit: Exit,
    ) {
        match shape(expr) {
            Shape::Block(_) | Shape::Braces | Shape::Leaves | Shape::Other => {}
            Shape::If(found) => {
                self.fix_end(&found.then_branch, exit);
                self.fix_else(found, exit);
            }
            Shape::Match(found) => {
                for arm in &found.arms {
                    self.fix_other(&arm.body, exit);
                }
            }
        }
    }

    fn fix_else(
        &mut self,
        found: &syn::ExprIf,
        exit: Exit,
    ) {
        match &found.else_branch {
            None => {}
            Some((_, other)) => self.fix_other(other, exit),
        }
    }

    /// Removes the `else` of the last `if` of `block`: `exit` is what happens after the block.
    fn fix_end(
        &mut self,
        block: &syn::Block,
        exit: Exit,
    ) {
        match block.stmts.last().and_then(value_of) {
            None => {}
            Some(last) => self.fix_last(last, exit),
        }
    }

    fn fix_last(
        &mut self,
        last: &syn::Expr,
        exit: Exit,
    ) {
        self.edits
            .extend(as_if(last).and_then(|found| return self.split(found, Some(exit), true)));
        self.fix_branches(last, exit);
    }

    /// Goes on in an `else` or in the body of an arm. An `if` that is not in a block of its own stays: the
    /// code after it would run for the other branches too.
    fn fix_other(
        &mut self,
        branch: &syn::Expr,
        exit: Exit,
    ) {
        match plain_block(branch) {
            None => self.fix_branches(branch, exit),
            Some(block) => self.fix_end(block, exit),
        }
    }

    /// The text in the braces of `block`.
    fn inner(
        &self,
        block: &syn::Block,
    ) -> &'source str {
        let start = block.brace_token.span.open().byte_range().end;
        let end = block.brace_token.span.close().byte_range().start;
        return self.source.get(start..end).unwrap_or_default();
    }

    /// Whether only spaces are between two places.
    fn is_blank(
        &self,
        start: usize,
        end: usize,
    ) -> bool {
        return self
            .source
            .get(start..end)
            .is_some_and(|text| return text.trim().is_empty());
    }

    /// A new line when code is on the line after `end`: a comment before it would hide this code.
    fn line_end(
        &self,
        end: usize,
    ) -> &'static str {
        let rest = self.source.get(end..).unwrap_or_default();
        if rest.starts_with('\n') || rest.is_empty() {
            return "";
        }
        return "\n";
    }

    /// The code of the `else`, for after the `if`. `is_last` tells that no code comes after it.
    fn moved(
        &self,
        branch: &syn::Expr,
        exit: Option<Exit>,
        is_last: bool,
    ) -> Option<String> {
        let block = match plain_block(branch) {
            None => return Some(self.text(branch).to_owned()),
            Some(block) => block,
        };
        // An item is visible in its full block, also above the `if`.
        if has_statement(block, |statement| {
            return matches!(statement, syn::Stmt::Item(_));
        }) {
            return None;
        }
        let inner = self.inner(block);
        if is_last {
            let ends_function = exit == Some(Exit::Value);
            return Some(
                ends_function
                    .then(|| return self.closed(block, Exit::Value))
                    .flatten()
                    .unwrap_or_else(|| return inner.to_owned()),
            );
        }
        // The name of a `let` would be visible in the code after it.
        if has_statement(block, |statement| {
            return matches!(statement, syn::Stmt::Local(_));
        }) {
            return None;
        }
        return self.with_semicolon(block);
    }

    /// The edit that writes the `else` of `found` after it. None when a branch cannot leave early.
    fn split(
        &self,
        found: &syn::ExprIf,
        exit: Option<Exit>,
        is_last: bool,
    ) -> Option<Edit> {
        let (keyword, other) = found.else_branch.as_ref().or_none()?;
        // The value of a `let` lives until the end of the `else`.
        if !found.attrs.is_empty() || has_let(&found.cond) {
            return None;
        }
        let range = found.span().byte_range();
        let then_end = found.then_branch.brace_token.span.close().byte_range().end;
        let word = keyword.span.byte_range();
        // A comment around the word `else` has no place after the fix.
        if !self.is_blank(then_end, word.start)
            || !self.is_blank(
                word.end,
                other.span().byte_range().start,
            )
        {
            return None;
        }
        let then_text = match exit {
            None if leaves(&found.then_branch) => self.inner(&found.then_branch).to_owned(),
            None => return None,
            Some(exit) => self.closed(&found.then_branch, exit).or_none()?,
        };
        let moved = self.moved(other, exit, is_last).or_none()?;
        let head = found.then_branch.brace_token.span.open().byte_range().end;
        let text = format!(
            "{}{then_text}}}\n{}{}",
            self.source.get(range.start..head).or_none()?,
            moved.trim(),
            self.line_end(range.end)
        );
        return Some(Edit::new(range, text));
    }

    /// The edit that writes `return if a { b } else { c };` as two returns.
    fn split_return(
        &self,
        statement: &syn::Stmt,
    ) -> Option<Edit> {
        let found = returned_value(statement).and_then(as_if).or_none()?;
        let (_, other) = found.else_branch.as_ref().or_none()?;
        let edit = self.split(found, Some(Exit::Value), true).or_none()?;
        let range = statement.span().byte_range();
        if !self.is_blank(
            range.start.checked_add("return".len()).or_none()?,
            edit.start(),
        ) {
            return None;
        }
        // The next `if` of a chain takes the `return`: the next round removes its `else`.
        match plain_block(other) {
            None => {
                let next = self.text(other);
                let first = edit.text().trim_end().strip_suffix(next).or_none()?;
                return Some(Edit::new(
                    range,
                    format!("{first}return {next};"),
                ));
            }
            Some(block) => {
                self.closed(block, Exit::Value).or_none()?;
                return Some(Edit::new(range, edit.text().to_owned()));
            }
        }
    }

    fn text(
        &self,
        expr: &syn::Expr,
    ) -> &'source str {
        return self.source.get(expr.span().byte_range()).unwrap_or_default();
    }

    /// The text of `block` with a `;` after its last expression, when it needs one.
    fn with_semicolon(
        &self,
        block: &syn::Block,
    ) -> Option<String> {
        let inner = self.inner(block);
        let end = match block.stmts.last() {
            Some(syn::Stmt::Expr(last, None)) if needs_semicolon(last) => last.span().byte_range().end,
            Some(syn::Stmt::Macro(last)) if last.semi_token.is_none() => last.span().byte_range().end,
            None | Some(syn::Stmt::Expr(..) | syn::Stmt::Item(_) | syn::Stmt::Local(_) | syn::Stmt::Macro(_)) => {
                return Some(inner.to_owned());
            }
        };
        let start = block.brace_token.span.open().byte_range().end;
        let at = end.checked_sub(start).or_none()?;
        return Some(format!(
            "{};{}",
            inner.get(..at).or_none()?,
            inner.get(at..).or_none()?
        ));
    }

    /// The text of `block`, whose last expression is `last`, with a `return` before this expression.
    fn with_value(
        &self,
        block: &syn::Block,
        last: &syn::Stmt,
    ) -> Option<String> {
        let has_value = matches!(last, syn::Stmt::Macro(last) if last.semi_token.is_none())
            || matches!(last, syn::Stmt::Expr(value, None) if matches!(shape(value), Shape::Other));
        if !has_value {
            return None;
        }
        let start = block.brace_token.span.open().byte_range().end;
        let place = last.span().byte_range();
        return Some(format!(
            "{}return {};{}",
            self.source.get(start..place.start).or_none()?,
            self.source.get(place.clone()).or_none()?,
            self.source
                .get(place.end..block.brace_token.span.close().byte_range().start)
                .or_none()?
        ));
    }

    /// The text of `block` with `word` as its last statement. None when its last `if` has an `else`: this
    /// one goes away first.
    fn with_word(
        &self,
        block: &syn::Block,
        word: &str,
    ) -> Option<String> {
        let ends_with_else = block
            .stmts
            .last()
            .and_then(value_of)
            .and_then(as_if)
            .is_some_and(|last| return last.else_branch.is_some());
        if ends_with_else {
            return None;
        }
        return Some(format!(
            "{}\n{word};\n",
            self.with_semicolon(block).or_none()?.trim_end()
        ));
    }
}

impl Visit<'_> for ElseFixer<'_> {
    fn visit_block(
        &mut self,
        i: &syn::Block,
    ) {
        let last = i.stmts.len().saturating_sub(1);
        for (statement, at) in i.stmts.iter().zip(0_usize..) {
            self.edits.extend(self.split_return(statement));
            match value_of(statement).and_then(as_if) {
                None => {}
                Some(found) => self.edits.extend(self.split(found, None, at == last)),
            }
        }
        visit::visit_block(self, i);
    }

    fn visit_expr_for_loop(
        &mut self,
        i: &syn::ExprForLoop,
    ) {
        self.fix_end(&i.body, Exit::Continue);
        visit::visit_expr_for_loop(self, i);
    }

    fn visit_expr_loop(
        &mut self,
        i: &syn::ExprLoop,
    ) {
        self.fix_end(&i.body, Exit::Continue);
        visit::visit_expr_loop(self, i);
    }

    fn visit_expr_while(
        &mut self,
        i: &syn::ExprWhile,
    ) {
        self.fix_end(&i.body, Exit::Continue);
        visit::visit_expr_while(self, i);
    }

    fn visit_impl_item_fn(
        &mut self,
        i: &syn::ImplItemFn,
    ) {
        self.fix_end(&i.block, exit_of(&i.sig));
        visit::visit_impl_item_fn(self, i);
    }

    fn visit_item_fn(
        &mut self,
        i: &syn::ItemFn,
    ) {
        self.fix_end(&i.block, exit_of(&i.sig));
        visit::visit_item_fn(self, i);
    }

    fn visit_trait_item_fn(
        &mut self,
        i: &syn::TraitItemFn,
    ) {
        match &i.default {
            None => {}
            Some(block) => self.fix_end(block, exit_of(&i.sig)),
        }
        visit::visit_trait_item_fn(self, i);
    }
}

/// The edits that remove the simple `else` of `syntax`, read from `source`.
pub(crate) fn else_edits(
    source: &str,
    syntax: &syn::File,
) -> Vec<Edit> {
    let mut fixer = ElseFixer {
        edits: Vec::new(),
        source,
    };
    fixer.visit_file(syntax);
    return fixer.edits;
}

fn as_if(expr: &syn::Expr) -> Option<&syn::ExprIf> {
    match shape(expr) {
        Shape::Block(_) | Shape::Braces | Shape::Leaves | Shape::Match(_) | Shape::Other => {
            return None;
        }
        Shape::If(found) => return Some(found),
    }
}

const fn exit_of(signature: &syn::Signature) -> Exit {
    match signature.output {
        syn::ReturnType::Default => return Exit::Return,
        syn::ReturnType::Type(..) => return Exit::Value,
    }
}

/// Whether a condition has a `let`, alone or in a chain.
fn has_let(condition: &syn::Expr) -> bool {
    return matches!(condition, syn::Expr::Let(_))
        || matches!(condition, syn::Expr::Binary(both)
            if has_let(&both.left) || has_let(&both.right));
}

fn has_statement(
    block: &syn::Block,
    is_wanted: fn(&syn::Stmt) -> bool,
) -> bool {
    return block.stmts.iter().any(is_wanted);
}

/// Whether the code after `block` never runs from it.
fn leaves(block: &syn::Block) -> bool {
    return matches!(block.stmts.last(), Some(syn::Stmt::Expr(last, _))
            if matches!(shape(last), Shape::Leaves))
        || matches!(block.stmts.last(), Some(syn::Stmt::Macro(last)) if stops(&last.mac));
}

/// Whether an expression needs a `;` before the next statement.
fn needs_semicolon(expr: &syn::Expr) -> bool {
    return matches!(
        shape(expr),
        Shape::Leaves | Shape::Other
    );
}

/// The block of `expr`, when it is only a block.
fn plain_block(expr: &syn::Expr) -> Option<&syn::Block> {
    match shape(expr) {
        Shape::Block(found) if found.attrs.is_empty() && found.label.is_none() => {
            return Some(&found.block);
        }
        Shape::Block(_) | Shape::Braces | Shape::If(_) | Shape::Leaves | Shape::Match(_) | Shape::Other => return None,
    }
}

/// The value of a statement `return value;`.
fn returned_value(statement: &syn::Stmt) -> Option<&syn::Expr> {
    match statement {
        syn::Stmt::Expr(syn::Expr::Return(exit), _) if exit.attrs.is_empty() => {
            return exit.expr.as_deref();
        }
        syn::Stmt::Expr(..) | syn::Stmt::Item(_) | syn::Stmt::Local(_) | syn::Stmt::Macro(_) => {
            return None;
        }
    }
}

fn shape(expr: &syn::Expr) -> Shape<'_> {
    match expr {
        syn::Expr::Block(found) => return Shape::Block(found),
        syn::Expr::Const(_)
        | syn::Expr::ForLoop(_)
        | syn::Expr::Loop(_)
        | syn::Expr::TryBlock(_)
        | syn::Expr::Unsafe(_)
        | syn::Expr::While(_) => return Shape::Braces,
        syn::Expr::Break(_) | syn::Expr::Continue(_) | syn::Expr::Return(_) => {
            return Shape::Leaves;
        }
        syn::Expr::If(found) => return Shape::If(found),
        syn::Expr::Macro(found) if stops(&found.mac) => return Shape::Leaves,
        syn::Expr::Match(found) => return Shape::Match(found),
        syn::Expr::Array(_)
        | syn::Expr::Assign(_)
        | syn::Expr::Async(_)
        | syn::Expr::Await(_)
        | syn::Expr::Binary(_)
        | syn::Expr::Call(_)
        | syn::Expr::Cast(_)
        | syn::Expr::Closure(_)
        | syn::Expr::Field(_)
        | syn::Expr::Group(_)
        | syn::Expr::Index(_)
        | syn::Expr::Infer(_)
        | syn::Expr::Let(_)
        | syn::Expr::Lit(_)
        | syn::Expr::Macro(_)
        | syn::Expr::MethodCall(_)
        | syn::Expr::Paren(_)
        | syn::Expr::Path(_)
        | syn::Expr::Range(_)
        | syn::Expr::RawAddr(_)
        | syn::Expr::Reference(_)
        | syn::Expr::Repeat(_)
        | syn::Expr::Struct(_)
        | syn::Expr::Try(_)
        | syn::Expr::Tuple(_)
        | syn::Expr::Unary(_)
        | syn::Expr::Verbatim(_)
        | syn::Expr::Yield(_)
        | _ => return Shape::Other,
    }
}

fn stops(mac: &syn::Macro) -> bool {
    return STOPS.iter().any(|name| return mac.path.is_ident(name));
}

/// The expression of a statement without a `;`: the last one of a block is its value.
const fn value_of(statement: &syn::Stmt) -> Option<&syn::Expr> {
    match statement {
        syn::Stmt::Expr(value, None) => return Some(value),
        syn::Stmt::Expr(..) | syn::Stmt::Item(_) | syn::Stmt::Local(_) | syn::Stmt::Macro(_) => {
            return None;
        }
    }
}
