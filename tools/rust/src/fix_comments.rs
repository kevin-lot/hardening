//! Cuts the comments that are over the width between two words. The words stay the same.

// hardening-rule: short-comments

use std::iter;

use quote::ToTokens as _;

use crate::comments::Comment;
use crate::comments::Excess;
use crate::comments::MAX_WIDTH;
use crate::comments::comments;
use crate::comments::is_directive;
use crate::exit::OrNone as _;
use crate::fix::Edit;

/// The first words that start a list or a quote in Markdown.
const LIST_SIGNS: [&str; 4] = ["*", "+", "-", ">"];

/// The signs of the comments that the fix cuts. The longest one of the same start comes first.
const SIGNS: [&str; 3] = ["//!", "///", "//"];

/// A line of a comment: what comes before its text, and its text.
#[derive(Clone, Copy)]
struct TextLine<'source> {
    prefix: &'source str,
    text: &'source str,
}

impl<'source> TextLine<'source> {
    /// The parts of `line`. None when its text is not simple: an empty line, a code, a directive.
    fn parse(line: &'source str) -> Option<Self> {
        let start = line.trim_start();
        let sign = SIGNS.iter().find(|sign| return start.starts_with(**sign)).or_none()?;
        let text = start
            .strip_prefix(sign)
            .or_none()?
            .strip_prefix(' ')
            .or_none()?
            .trim_end();
        if text.is_empty() || text.starts_with(' ') || is_directive(text) {
            return None;
        }
        let end = line.trim_end().len().saturating_sub(text.len());
        let prefix = line.get(..end).or_none()?;
        return Some(Self { prefix, text });
    }
}

/// The edits that cut each comment over the width, when it then has 2 lines at most.
pub(crate) fn comment_edits(
    source: &str,
    syntax: &syn::File,
) -> Vec<Edit> {
    let starts: Vec<usize> = iter::once(0)
        .chain(
            source
                .match_indices('\n')
                .map(|(place, _)| return place.saturating_add(1)),
        )
        .collect();
    return comments(source, syntax.to_token_stream())
        .iter()
        .filter(|comment| {
            return matches!(
                comment.excess(),
                Some(Excess::Characters(_))
            );
        })
        .filter_map(|comment| return comment_edit(comment, &starts))
        .collect();
}

/// The edit that cuts `comment`. `starts` are the places of the lines of the source.
fn comment_edit(
    comment: &Comment<'_>,
    starts: &[usize],
) -> Option<Edit> {
    let lines = cut_lines(comment.texts()).or_none()?;
    let cut = comment.with_texts(lines.iter().map(String::as_str).collect());
    if cut.excess().is_some() {
        return None;
    }
    let first = comment.line().saturating_sub(1);
    let last = first.saturating_add(comment.texts().len()).saturating_sub(1);
    let start = *starts.get(first).or_none()?;
    let end = starts
        .get(last)
        .or_none()?
        .saturating_add(comment.texts().last().or_none()?.len());
    return Some(Edit::new(start..end, lines.join("\n")));
}

/// `texts` with each group of lines over the width cut again. None when a cut changes a meaning.
fn cut_lines(texts: &[&str]) -> Option<Vec<String>> {
    let mut lines = Vec::new();
    let mut in_code = false;
    let mut group: Vec<TextLine<'_>> = Vec::new();
    for text in texts {
        let is_fence = text.contains("```");
        let parsed = TextLine::parse(text).filter(|_| return !in_code && !is_fence);
        in_code ^= is_fence;
        match parsed {
            None => {
                lines.extend(wrap(&group).or_none()?);
                group.clear();
                lines.push((*text).to_owned());
            }
            Some(line) => group.push(line),
        }
    }
    lines.extend(wrap(&group).or_none()?);
    return Some(lines);
}

/// Whether `line` starts with a sign that has a meaning: a list, a title, a table, a quote, a tag.
fn starts_with_sign(line: &str) -> bool {
    let first = line.split(' ').next().unwrap_or_default();
    let is_number = first
        .strip_suffix(['.', ')'])
        .is_some_and(|number| return number.parse::<u32>().is_ok());
    let is_title = first.starts_with('#') && first.trim_start_matches('#').is_empty();
    return is_number || is_title || LIST_SIGNS.contains(&first) || first.starts_with(['@', '|']);
}

/// The lines of `group`, cut at the width when one is over it. None when a cut changes a meaning.
fn wrap(group: &[TextLine<'_>]) -> Option<Vec<String>> {
    let full = |line: &TextLine<'_>| return format!("{}{}", line.prefix, line.text);
    let lines: Vec<String> = group.iter().map(full).collect();
    if lines.iter().all(|line| return line.chars().count() <= MAX_WIDTH) {
        return Some(lines);
    }
    let prefix = group.first().or_none()?.prefix;
    if group
        .iter()
        .any(|line| return starts_with_sign(line.text) || line.text.contains("  "))
    {
        return None;
    }
    let mut cut: Vec<String> = Vec::new();
    for word in group.iter().flat_map(|line| return line.text.split(' ')) {
        match cut.last_mut() {
            Some(line) if line.chars().count().saturating_add(word.chars().count()) < MAX_WIDTH => {
                line.push(' ');
                line.push_str(word);
            }
            None | Some(_) => cut.push(format!("{prefix}{word}")),
        }
    }
    let changes_meaning = cut
        .iter()
        .filter_map(|line| return line.strip_prefix(prefix))
        .any(|text| return starts_with_sign(text) || is_directive(text));
    if changes_meaning {
        return None;
    }
    return Some(cut);
}
