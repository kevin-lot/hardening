//! Corrects the code that is not in order, the simple `else` and the wide comments, when the behaviour stays the same.

// hardening-rule: no-else
// hardening-rule: order-rust

use std::ops::Range;

use proc_macro2::TokenStream;
use proc_macro2::TokenTree;
use quote::ToTokens as _;

use crate::ActiveRules;
use crate::Rule;
use crate::exit::OrError as _;
use crate::fix_comments::comment_edits;
use crate::fix_else::else_edits;
use crate::fix_order::order_edits;

/// Finds the edits of one rule in a source.
type FindEdits = fn(&str, &syn::File) -> Vec<Edit>;

/// The words that the fix of rule short-comments adds or removes.
const COMMENT_WORDS: [&str; 3] = ["//", "//!", "///"];

/// The words that the fix of rule no-else adds or removes.
const ELSE_WORDS: [&str; 7] = [
    ",",
    ";",
    "continue",
    "else",
    "return",
    "{",
    "}",
];

/// More rounds than the depth of any code: a round corrects one level of the blocks at least.
const MAX_ROUNDS: usize = 100;

/// The words that the fix of rule order-rust adds.
const ORDER_WORDS: [&str; 1] = [","];

/// The reason why the fix of a file stops. The file stays as it is.
#[derive(Debug, thiserror::Error)]
pub(crate) enum FixError {
    #[error("the fix would lose code or a comment")]
    Lost,
    #[error("cannot parse: {0}")]
    Parse(syn::Error),
}

/// A new text for a part of the source.
#[derive(Debug)]
pub(crate) struct Edit {
    range: Range<usize>,
    text: String,
}

impl Edit {
    pub(crate) const fn new(
        range: Range<usize>,
        text: String,
    ) -> Self {
        return Self { range, text };
    }

    pub(crate) const fn start(&self) -> usize {
        return self.range.start;
    }

    pub(crate) const fn text(&self) -> &str {
        return self.text.as_str();
    }
}

/// `source` with the fixes of the active rules.
pub(crate) fn fix_source(
    source: &str,
    active: &ActiveRules,
) -> Result<String, FixError> {
    let mut text = source.to_owned();
    if active.has(Rule::NoElse) {
        text = apply_all(&text, else_edits, &ELSE_WORDS).or_error()?;
    }
    if active.has(Rule::OrderRust) {
        text = apply_all(&text, order_edits, &ORDER_WORDS).or_error()?;
    }
    if active.has(Rule::ShortComments) {
        text = apply_all(&text, comment_edits, &COMMENT_WORDS).or_error()?;
    }
    return Ok(text);
}

/// `source` with `edits`. An edit inside another one waits for the next round.
fn apply(
    source: &str,
    mut edits: Vec<Edit>,
) -> String {
    edits.sort_by_key(|edit| return edit.range.start);
    let mut text = String::new();
    let mut end = 0;
    for edit in edits {
        if edit.range.start < end {
            continue;
        }
        text.push_str(source.get(end..edit.range.start).unwrap_or_default());
        text.push_str(&edit.text);
        end = edit.range.end;
    }
    text.push_str(source.get(end..).unwrap_or_default());
    return text;
}

/// Applies the edits of `find` until it finds none: a block can hold another one to correct.
fn apply_all(
    source: &str,
    find: FindEdits,
    free: &[&str],
) -> Result<String, FixError> {
    let mut text = source.to_owned();
    for _ in 0..MAX_ROUNDS {
        let syntax = syn::parse_file(&text).map_err(FixError::Parse).or_error()?;
        // The places that `syn` gives do not count these first characters.
        if syntax.shebang.is_some() || text.starts_with('\u{feff}') {
            return Ok(text);
        }
        let edits = find(&text, &syntax);
        if edits.is_empty() {
            break;
        }
        text = apply(&text, edits);
    }
    if text != source && words(source, free).or_error()? != words(&text, free).or_error()? {
        return Err(FixError::Lost);
    }
    return Ok(text);
}

/// The places of the tokens, without the groups: each group gives its two signs and its content.
fn leaves(tokens: TokenStream) -> Vec<Range<usize>> {
    let mut found = Vec::new();
    for token in tokens {
        match token {
            TokenTree::Group(group) => {
                found.push(group.span_open().byte_range());
                found.extend(leaves(group.stream()));
                found.push(group.span_close().byte_range());
            }
            TokenTree::Ident(_) | TokenTree::Literal(_) | TokenTree::Punct(_) => {
                found.push(token.span().byte_range());
            }
        }
    }
    return found;
}

/// The sorted words of `source`, in the code and in the comments, without the words of `free`.
fn words(
    source: &str,
    free: &[&str],
) -> Result<Vec<String>, FixError> {
    let syntax = syn::parse_file(source).map_err(FixError::Parse).or_error()?;
    let mut places = leaves(syntax.to_token_stream());
    places.sort_by_key(|place| return place.start);
    let mut found: Vec<&str> = Vec::new();
    let mut end = 0;
    for place in places {
        // The tokens of a doc comment have the same place.
        if place.start < end {
            continue;
        }
        let comments = source.get(end..place.start).unwrap_or_default();
        found.extend(comments.split_whitespace());
        end = place.end;
        let token = source.get(place).unwrap_or_default();
        // A doc comment is one token: its fix moves its words.
        if token.starts_with("//") {
            found.extend(token.split_whitespace());
            continue;
        }
        found.push(token);
    }
    let comments = source.get(end..).unwrap_or_default();
    found.extend(comments.split_whitespace());
    found.retain(|word| return !free.contains(word));
    found.sort_unstable();
    return Ok(found.into_iter().map(str::to_owned).collect());
}
