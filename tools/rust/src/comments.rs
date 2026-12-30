//! Checks the length of the comments (rule short-comments).

// hardening-rule: short-comments

use std::collections::HashSet;

use proc_macro2::TokenStream;
use proc_macro2::TokenTree;

/// The most lines that a comment can have.
const MAX_LINES: usize = 2;

/// The titles that clippy asks for in a doc comment. Each one starts a new part.
const TITLES: [&str; 3] = ["# Errors", "# Panics", "# Safety"];

/// A comment that is too long.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub(crate) struct LongComment {
    line: usize,
    lines: usize,
}

impl LongComment {
    pub(crate) const fn line(self) -> usize {
        return self.line;
    }

    pub(crate) fn message(self) -> String {
        return format!(
            "comment of {} lines: write {MAX_LINES} at most, that tell why",
            self.lines
        );
    }
}

/// The kinds of comments. Two kinds that follow each other are two comments.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
enum Kind {
    Block,
    Inner,
    Line,
    Outer,
}

/// A comment of the source, with the text of its lines.
struct Comment<'source> {
    kind: Kind,
    line: usize,
    texts: Vec<&'source str>,
}

impl Comment<'_> {
    /// The lines of its longest part, without the directives and the code blocks.
    fn longest_part(&self) -> usize {
        let mut in_code = false;
        let mut longest = 0;
        let mut part = Vec::new();
        for text in &self.texts {
            let body = body(text);
            if body.starts_with("```") {
                in_code = !in_code;
                continue;
            }
            if in_code || is_directive(body) {
                continue;
            }
            if TITLES.contains(&body) {
                longest = longest.max(length(&part));
                part.clear();
                continue;
            }
            part.push(body);
        }
        return longest.max(length(&part));
    }
}

/// The comments of `source` that are too long. `tokens` are its tokens: a text can hold a `//`.
pub(crate) fn long_comments(source: &str, tokens: TokenStream) -> Vec<LongComment> {
    let texts: Vec<&str> = source.lines().collect();
    return comments(source, &string_lines(&texts, tokens))
        .iter()
        .map(|comment| {
            return LongComment {
                line: comment.line,
                lines: comment.longest_part(),
            };
        })
        .filter(|comment| return comment.lines > MAX_LINES)
        .collect();
}

/// The text of a line of a comment, without its signs.
fn body(text: &str) -> &str {
    return text
        .trim()
        .trim_start_matches(['/', '*', '!'])
        .trim_end_matches("*/")
        .trim();
}

/// The comments of `source` that have their own lines.
fn comments<'source>(source: &'source str, strings: &HashSet<usize>) -> Vec<Comment<'source>> {
    let mut comments: Vec<Comment<'source>> = Vec::new();
    let mut in_block = false;
    let mut joins = false;
    for (text, line) in source.lines().zip(1_usize..) {
        let found = line_kind(text, in_block, strings.contains(&line));
        let kind = match found {
            None => {
                joins = false;
                continue;
            }
            Some(kind) => kind,
        };
        match comments.last_mut() {
            Some(last) if in_block || joins && kind != Kind::Block && last.kind == kind => {
                last.texts.push(text);
            }
            None | Some(_) => comments.push(Comment {
                kind,
                line,
                texts: vec![text],
            }),
        }
        in_block = kind == Kind::Block && !text.contains("*/");
        joins = true;
    }
    return comments;
}

/// Whether the line is for a tool, not for the reader.
fn is_directive(body: &str) -> bool {
    return body.starts_with("hardening-rule: ") || body.starts_with("order-check: ");
}

/// The kind of the comment that `start` begins, if there is one.
fn kind(start: &str) -> Option<Kind> {
    if start.starts_with("/*") {
        return Some(Kind::Block);
    }
    if start.starts_with("//!") {
        return Some(Kind::Inner);
    }
    if start.starts_with("///") {
        return Some(Kind::Outer);
    }
    return start.starts_with("//").then_some(Kind::Line);
}

/// The number of lines of a part, without the empty ones around it.
fn length(part: &[&str]) -> usize {
    let first = part.iter().position(|line| return !line.is_empty());
    let last = part.iter().rposition(|line| return !line.is_empty());
    return first.zip(last).map_or(0, |(first, last)| {
        return last.abs_diff(first).saturating_add(1);
    });
}

/// The kind of a line that can be in a block comment or in a text.
fn line_kind(text: &str, in_block: bool, in_string: bool) -> Option<Kind> {
    if in_block {
        return Some(Kind::Block);
    }
    if in_string {
        return None;
    }
    return kind(text.trim_start());
}

/// The lines that start inside a text. `texts` are the lines of the source.
fn string_lines(texts: &[&str], tokens: TokenStream) -> HashSet<usize> {
    let mut lines = HashSet::new();
    for token in tokens {
        match token {
            TokenTree::Group(group) => lines.extend(string_lines(texts, group.stream())),
            TokenTree::Ident(_) | TokenTree::Punct(_) => {}
            TokenTree::Literal(literal) => {
                let first = literal.span().start().line;
                // The text of a doc comment `/** … */` is a literal too.
                let is_doc = texts
                    .get(first.saturating_sub(1))
                    .is_some_and(|line| return line.trim_start().starts_with("/*"));
                if !is_doc {
                    lines.extend(first.saturating_add(1)..=literal.span().end().line);
                }
            }
        }
    }
    return lines;
}
