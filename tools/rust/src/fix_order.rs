//! Moves the code that is not in the order of rule order-rust, with its comments.

// hardening-rule: order-rust

use std::collections::HashSet;
use std::ops::Range;
use std::ptr;

use syn::punctuated::Punctuated;
use syn::spanned::Spanned;
use syn::visit;
use syn::visit::Visit;

use crate::Entry;
use crate::Group;
use crate::Name;
use crate::arm_keys;
use crate::exit::OrNone as _;
use crate::expected_order;
use crate::fix::Edit;
use crate::has_free_order;
use crate::is_kept;
use crate::item_attributes;
use crate::kept_lines;
use crate::line;
use crate::member_name;

/// The lines of an element: its comments just above, its code, and the comment at its end.
struct Chunk {
    end: usize,
    /// Where a comma is missing.
    missing_comma: Option<usize>,
    start: usize,
}

impl Chunk {
    /// The lines of `element`, which start after `floor`. None when it shares a line with other code.
    fn of(
        source: &str,
        element: &Element,
        floor: usize,
    ) -> Option<Self> {
        let before = source.get(floor..element.range.start).or_none()?;
        let indent = match before.rfind('\n') {
            None => before,
            Some(at) => before.get(at..).unwrap_or_default(),
        };
        if !indent.trim().is_empty() || floor > 0 && !before.contains('\n') {
            return None;
        }
        let rest = source
            .get(element.range.end..)
            .and_then(|after| return after.lines().next())
            .unwrap_or_default();
        if !rest.trim().is_empty() && !rest.trim_start().starts_with("//") {
            return None;
        }
        return Some(Self {
            end: element.range.end.checked_add(rest.trim_end().len()).or_none()?,
            missing_comma: element.place_of_comma(),
            start: start_of_comments(before, floor).unwrap_or_else(|| return element.range.start),
        });
    }

    fn text(
        &self,
        source: &str,
    ) -> String {
        match self.missing_comma {
            None => {
                return source.get(self.start..self.end).unwrap_or_default().to_owned();
            }
            Some(at) => {
                return format!(
                    "{},{}",
                    source.get(self.start..at).unwrap_or_default(),
                    source.get(at..self.end).unwrap_or_default()
                );
            }
        }
    }
}

/// An element of a list to sort.
struct Element {
    missing_comma: bool,
    /// For an item: its part of the file. A blank line is between two parts.
    part: Option<Part>,
    range: Range<usize>,
}

impl Element {
    /// Where the comma of the element goes, when it has none.
    const fn place_of_comma(&self) -> Option<usize> {
        if self.missing_comma {
            return Some(self.range.end);
        }
        return None;
    }
}

/// The edits that put a source in order.
struct OrderFixer<'source> {
    edits: Vec<Edit>,
    /// The lines of the comments `// hardening: keep`.
    kept: HashSet<usize>,
    source: &'source str,
}

impl OrderFixer<'_> {
    /// Sorts the items of a file, of a module or of an `impl`. An item without an entry keeps its place.
    fn sort_entries<T>(
        &mut self,
        items: &[T],
        entry_of: fn(&T) -> Option<Entry>,
    ) where
        T: Spanned,
    {
        let found: Vec<Option<Entry>> = items.iter().map(entry_of).collect();
        let elements: Vec<_> = items
            .iter()
            .zip(&found)
            .map(|(item, entry)| {
                return Element {
                    missing_comma: false,
                    part: entry.as_ref().map(Part::of),
                    range: item.span().byte_range(),
                };
            })
            .collect();
        let places: Vec<usize> = found
            .iter()
            .zip(0_usize..)
            .filter(|(entry, _)| return entry.is_some())
            .map(|(_, at)| return at)
            .collect();
        let entries: Vec<Entry> = found.into_iter().flatten().collect();
        let mut wanted: Vec<usize> = Vec::new();
        for entry in expected_order(&entries) {
            let place = entries
                .iter()
                .zip(&places)
                .find(|&(other, _)| return ptr::eq(other, entry))
                .map(|(_, at)| return *at);
            // Two types with the same name, for two systems, give their `impl` blocks twice.
            wanted.extend(place.filter(|at| return !wanted.contains(at)));
        }
        let mut wanted = wanted.into_iter();
        let order: Vec<usize> = (0..items.len())
            .map(|at| {
                if places.contains(&at) {
                    return wanted.next().unwrap_or_else(|| return at);
                }
                return at;
            })
            .collect();
        self.edits.extend(sort_lines(
            self.source,
            &elements,
            &order,
        ));
    }

    /// Sorts the fields of a struct literal or of a pattern.
    fn sort_fields<T>(
        &mut self,
        fields: &Punctuated<T, syn::Token![,]>,
        member_of: fn(&T) -> &syn::Member,
    ) where
        T: Spanned,
    {
        let names: Vec<Name> = fields
            .iter()
            .filter_map(|field| return member_name(member_of(field)))
            .collect();
        if names.len() != fields.len() {
            return;
        }
        let order = sorted_places(&names, |name| return name.text.clone());
        let values: Vec<Range<usize>> = fields.iter().map(|field| return field.span().byte_range()).collect();
        let elements: Vec<_> = fields
            .pairs()
            .zip(&values)
            .map(|(pair, value)| {
                let end = match pair.punct() {
                    None => value.end,
                    Some(comma) => comma.span().byte_range().end,
                };
                return Element {
                    missing_comma: pair.punct().is_none(),
                    part: None,
                    range: value.start..end,
                };
            })
            .collect();
        match sort_in_line(self.source, &values, &order) {
            None => self.edits.extend(sort_lines(
                self.source,
                &elements,
                &order,
            )),
            Some(edit) => self.edits.push(edit),
        }
    }
}

impl Visit<'_> for OrderFixer<'_> {
    fn visit_expr_match(
        &mut self,
        i: &syn::ExprMatch,
    ) {
        visit::visit_expr_match(self, i);
        let at = line(i.match_token.span);
        if is_kept(&self.kept, at, at) {
            return;
        }
        let keys = match arm_keys(&i.arms) {
            None => return,
            Some(keys) => keys,
        };
        let mut order = sorted_places(&keys, |arm| return arm.key.clone());
        // The last arm has no key when it takes all the other cases.
        order.extend(keys.len()..i.arms.len());
        let elements: Vec<_> = i
            .arms
            .iter()
            .map(|arm| {
                return Element {
                    missing_comma: arm.comma.is_none() && !matches!(arm.body.as_ref(), syn::Expr::Block(_)),
                    part: None,
                    range: arm.span().byte_range(),
                };
            })
            .collect();
        self.edits.extend(sort_lines(
            self.source,
            &elements,
            &order,
        ));
    }

    fn visit_expr_struct(
        &mut self,
        i: &syn::ExprStruct,
    ) {
        visit::visit_expr_struct(self, i);
        let at = line(i.path.span());
        if !is_kept(&self.kept, at, at) && has_free_order(i) {
            self.sort_fields(&i.fields, |field| return &field.member);
        }
    }

    fn visit_item_impl(
        &mut self,
        i: &syn::ItemImpl,
    ) {
        visit::visit_item_impl(self, i);
        self.sort_entries(&i.items, Entry::of_impl_item);
    }

    fn visit_item_mod(
        &mut self,
        i: &syn::ItemMod,
    ) {
        visit::visit_item_mod(self, i);
        match &i.content {
            None => {}
            Some((_, items)) if has_macros_in_order(items) => {}
            Some((_, items)) => self.sort_entries(items, Entry::of_item),
        }
    }

    fn visit_pat_struct(
        &mut self,
        i: &syn::PatStruct,
    ) {
        visit::visit_pat_struct(self, i);
        self.sort_fields(&i.fields, |field| return &field.member);
    }
}

/// A part of a file, between two blank lines.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
struct Part {
    group: Group,
    /// For a `mod` or a `use`: `cargo fmt` sorts those that have no blank line between them, and mixes
    /// the public ones with the private ones.
    is_public: bool,
}

impl Part {
    const fn of(entry: &Entry) -> Self {
        return Self {
            group: entry.group,
            is_public: entry.public && matches!(entry.group, Group::Mod | Group::Use),
        };
    }
}

/// The edits that put `syntax`, read from `source`, in order.
pub(crate) fn order_edits(
    source: &str,
    syntax: &syn::File,
) -> Vec<Edit> {
    let mut fixer = OrderFixer {
        edits: Vec::new(),
        kept: kept_lines(source),
        source,
    };
    if !has_macros_in_order(&syntax.items) {
        fixer.sort_entries(&syntax.items, Entry::of_item);
    }
    fixer.visit_file(syntax);
    return fixer.edits;
}

/// The lines of the elements. None when a comment between two elements is not just above one of them.
fn chunks(
    source: &str,
    elements: &[Element],
) -> Option<Vec<Chunk>> {
    let mut found: Vec<Chunk> = Vec::new();
    // The code before the first element stays: only its line and the comments just above matter.
    let mut floor = 0;
    for element in elements {
        let chunk = Chunk::of(source, element, floor).or_none()?;
        let gap = source.get(floor..chunk.start).or_none()?;
        let ends_with_comment = gap.trim_end().ends_with("*/") && !gap.ends_with("\n\n");
        if !found.is_empty() && !gap.trim().is_empty() || ends_with_comment {
            return None;
        }
        floor = chunk.end;
        found.push(chunk);
    }
    let after = source.get(floor..).unwrap_or_default().trim_start();
    if after.starts_with("//") || after.starts_with("/*") {
        return None;
    }
    return Some(found);
}

/// Whether the order of `items` has a meaning: a `macro_rules!` comes before its first use.
fn has_macros_in_order(items: &[syn::Item]) -> bool {
    return items.iter().any(|item| {
        return matches!(item, syn::Item::Macro(item) if item.mac.path.is_ident("macro_rules"))
            || item_attributes(item)
                .iter()
                .any(|attr| return attr.path().is_ident("macro_use"));
    });
}

/// Whether `text` is a comment on one line that is not a part of the code, as `///` and `//!` are.
fn is_plain_comment(text: &str) -> bool {
    let text = text.trim();
    return text.starts_with("//") && !text.starts_with("//!")
        || text.starts_with("/*") && !text.starts_with("/*!") && text.ends_with("*/");
}

/// The edit that sorts elements with only commas and spaces between them. None when it has nothing to
/// sort, or when a comment is between them.
fn sort_in_line(
    source: &str,
    values: &[Range<usize>],
    order: &[usize],
) -> Option<Edit> {
    if order.is_sorted() {
        return None;
    }
    let first = values.first().or_none()?;
    let above = source.get(..first.start).or_none()?.trim_end();
    if above.ends_with("*/") || above.lines().last().is_some_and(|text| return text.contains("//")) {
        return None;
    }
    let mut end = first.start;
    let mut text = String::new();
    for (value, from) in values.iter().zip(order) {
        let gap = source.get(end..value.start).or_none()?;
        if !gap.replace(',', "").trim().is_empty() {
            return None;
        }
        text.push_str(gap);
        text.push_str(source.get(values.get(*from).or_none()?.clone()).or_none()?);
        end = value.end;
    }
    // A comment at the end of a line follows its element: the lines move, not the values.
    let rest = source.get(end..).unwrap_or_default();
    if rest.trim_start_matches(',').trim_start().starts_with('/') {
        return None;
    }
    return Some(Edit::new(first.start..end, text));
}

/// The edit that puts the lines of `elements` in `order`. None when it has nothing to sort, or when it
/// does not know the place of a comment.
fn sort_lines(
    source: &str,
    elements: &[Element],
    order: &[usize],
) -> Option<Edit> {
    if order.is_sorted() {
        return None;
    }
    let chunks = chunks(source, elements).or_none()?;
    let mut text = String::new();
    let mut before: Option<usize> = None;
    for &at in order {
        let chunk = chunks.get(at).or_none()?;
        match before {
            None => {}
            Some(before) => text.push_str(&space(source, elements, &chunks, before..at).or_none()?),
        }
        text.push_str(&chunk.text(source));
        before = Some(at);
    }
    return Some(Edit::new(
        chunks.first().or_none()?.start..chunks.last().or_none()?.end,
        text,
    ));
}

/// The places of `values` in the order of their keys.
fn sorted_places<T, K>(
    values: &[T],
    key: impl Fn(&T) -> K,
) -> Vec<usize>
where
    K: Ord,
{
    let mut keyed: Vec<_> = values.iter().map(key).zip(0_usize..).collect();
    keyed.sort();
    return keyed.into_iter().map(|(_, at)| return at).collect();
}

/// The space between two elements that follow each other after the sort: `pair` gives their places
/// before it. Old neighbours keep their space.
fn space(
    source: &str,
    elements: &[Element],
    chunks: &[Chunk],
    pair: Range<usize>,
) -> Option<String> {
    let first = chunks.get(pair.start).or_none()?;
    let second = chunks.get(pair.end).or_none()?;
    if pair.start.checked_add(1) == Some(pair.end) {
        return source.get(first.end..second.start).map(str::to_owned);
    }
    let line_start = source
        .get(..second.start)
        .or_none()?
        .rfind('\n')
        .map(|at| return at.saturating_add(1))
        .unwrap_or_default();
    let indent = source.get(line_start..second.start).or_none()?;
    let first_part = elements.get(pair.start).or_none()?.part;
    let second_part = elements.get(pair.end).or_none()?.part;
    let is_long = first.text(source).contains('\n') || second.text(source).contains('\n');
    let is_import = first_part.is_some_and(|part| return part.group == Group::Use);
    if first_part != second_part || is_long && first_part.is_some() && !is_import {
        return Some(format!("\n\n{indent}"));
    }
    return Some(format!("\n{indent}"));
}

/// Where the comments just above an element start: the last lines of `before`, which starts at `floor`.
fn start_of_comments(
    before: &str,
    floor: usize,
) -> Option<usize> {
    let mut end = before.rfind('\n').or_none()?;
    let mut start = None;
    loop {
        let line_start = before
            .get(..end)
            .or_none()?
            .rfind('\n')
            .map(|at| return at.saturating_add(1))
            .unwrap_or_default();
        let text = before.get(line_start..end).or_none()?;
        if !is_plain_comment(text) {
            return start;
        }
        let indent = text.len().saturating_sub(text.trim_start().len());
        start = Some(floor.saturating_add(line_start).saturating_add(indent));
        if line_start == 0 {
            return start;
        }
        end = line_start.saturating_sub(1);
    }
}
