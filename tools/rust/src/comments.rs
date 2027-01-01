//! Checks the length of the comments (rule short-comments).

// hardening-rule: short-comments

use std::collections::HashSet;

use proc_macro2::TokenStream;
use proc_macro2::TokenTree;

use crate::exit::OrNone as _;

/// The most characters that a line of a comment can have: the width of rule line-width.
pub(crate) const MAX_WIDTH: usize = 120;

/// The most lines that a comment can have.
const MAX_LINES: usize = 2;

/// The titles that clippy asks for in a doc comment. Each one starts a new part.
const TITLES: [&str; 3] = ["# Errors", "# Panics", "# Safety"];

/// What is too long in a comment: its number of lines, or its longest line.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub(crate) enum Excess {
    Characters(usize),
    Lines(usize),
}

/// A comment of the source, with the text of its lines.
pub(crate) struct Comment<'source> {
    kind: Kind,
    line: usize,
    texts: Vec<&'source str>,
}

impl<'source> Comment<'source> {
    /// What is too long. A comment with a word that is too long for one line, as a link, can have it.
    pub(crate) fn excess(&self) -> Option<Excess> {
        let lines = self.longest_part();
        if lines > MAX_LINES {
            return Some(Excess::Lines(lines));
        }
        let read = self.read_lines();
        let longest = read
            .iter()
            .map(|text| return text.chars().count())
            .max()
            .unwrap_or_default();
        let has_long_word = read.iter().any(|text| return has_long_word(text));
        if longest <= MAX_WIDTH || has_long_word {
            return None;
        }
        return Some(Excess::Characters(longest));
    }

    pub(crate) const fn line(&self) -> usize {
        return self.line;
    }

    pub(crate) fn texts(&self) -> &[&'source str] {
        return &self.texts;
    }

    /// The same comment with other `texts`.
    pub(crate) const fn with_texts<'text>(
        &self,
        texts: Vec<&'text str>,
    ) -> Comment<'text> {
        return Comment {
            kind: self.kind,
            line: self.line,
            texts,
        };
    }

    /// The lines of its longest part, without the directives and the code blocks.
    fn longest_part(&self) -> usize {
        let mut longest = 0;
        let mut part = Vec::new();
        for text in self.read_lines() {
            let body = body(text);
            if TITLES.contains(&body) {
                longest = longest.max(length(&part));
                part.clear();
                continue;
            }
            part.push(body);
        }
        return longest.max(length(&part));
    }

    /// The lines that a reader reads: no directive, no code block.
    fn read_lines(&self) -> Vec<&'source str> {
        let mut in_code = false;
        let mut lines = Vec::new();
        for text in &self.texts {
            let body = body(text);
            if body.starts_with("```") {
                in_code = !in_code;
                continue;
            }
            if !in_code && !is_directive(body) {
                lines.push(*text);
            }
        }
        return lines;
    }
}

/// A comment that is too long.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub(crate) struct LongComment {
    excess: Excess,
    line: usize,
}

impl LongComment {
    pub(crate) const fn line(self) -> usize {
        return self.line;
    }

    pub(crate) fn message(self) -> String {
        match self.excess {
            Excess::Characters(characters) => {
                return format!("comment with a line of {characters} characters: write {MAX_WIDTH} at most");
            }
            Excess::Lines(lines) => {
                return format!("comment of {lines} lines: write {MAX_LINES} at most, that tell why");
            }
        }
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

/// The comments of `source` that have their own lines. `tokens` are its tokens.
pub(crate) fn comments(
    source: &str,
    tokens: TokenStream,
) -> Vec<Comment<'_>> {
    let texts: Vec<&str> = source.lines().collect();
    let strings = string_lines(&texts, tokens);
    let mut comments: Vec<Comment<'_>> = Vec::new();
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
pub(crate) fn is_directive(body: &str) -> bool {
    return body.starts_with("hardening-rule: ") || body.starts_with("hardening: ");
}

/// The comments of `source` that are too long. `tokens` are its tokens: a text can hold a `//`.
pub(crate) fn long_comments(
    source: &str,
    tokens: TokenStream,
) -> Vec<LongComment> {
    return comments(source, tokens)
        .iter()
        .filter_map(|comment| {
            let excess = comment.excess().or_none()?;
            return Some(LongComment {
                excess,
                line: comment.line,
            });
        })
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

/// Whether a word of `text` is too long for a line of its own.
fn has_long_word(text: &str) -> bool {
    let start = text.trim_start();
    let signs = start
        .chars()
        .take_while(|sign| return matches!(sign, '/' | '*' | '!'))
        .count();
    // The space after the signs counts too.
    let prefix = text
        .len()
        .saturating_sub(start.len())
        .saturating_add(signs)
        .saturating_add(1);
    return text.split_whitespace().any(|word| {
        return prefix.saturating_add(word.chars().count()) > MAX_WIDTH;
    });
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
    if start.starts_with("//") {
        return Some(Kind::Line);
    }
    return None;
}

/// The number of lines of a part, without the empty ones around it.
fn length(part: &[&str]) -> usize {
    let first = part.iter().position(|line| return !line.is_empty());
    let last = part.iter().rposition(|line| return !line.is_empty());
    match first.zip(last) {
        None => return 0,
        Some((first, last)) => return last.abs_diff(first).saturating_add(1),
    }
}

/// The kind of a line that can be in a block comment or in a text.
fn line_kind(
    text: &str,
    in_block: bool,
    in_string: bool,
) -> Option<Kind> {
    if in_block {
        return Some(Kind::Block);
    }
    if in_string {
        return None;
    }
    return kind(text.trim_start());
}

/// The lines that start inside a text. `texts` are the lines of the source.
fn string_lines(
    texts: &[&str],
    tokens: TokenStream,
) -> HashSet<usize> {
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
