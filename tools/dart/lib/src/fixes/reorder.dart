/// Edits that put declarations in a new order, each in the place of another.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/source/source_range.dart';

import '../edit.dart';

/// The edits that put each of [sorted] in the place of the item of [items] at
/// its index. Null when a plain comment would stay in its place.
List<Edit>? reorderEdits({
  required String content,
  required String Function(Declaration) group,
  required List<Declaration> items,
  required List<Declaration> sorted,
}) {
  for (final item in items) {
    // The token before the first one of the file ends before the file.
    final start = (_tokenBefore(item)?.end ?? 0).clamp(0, item.offset);
    final gap = content.substring(start, item.offset);
    if (gap.contains('//') || gap.contains('/*')) return null;
  }
  final moves = [
    for (var i = 0; i < items.length; i++)
      if (items[i] != sorted[i])
        Edit(
          range: SourceRange(items[i].offset, items[i].length),
          text: content.substring(sorted[i].offset, sorted[i].end),
        ),
  ];
  if (moves.isEmpty) return moves;
  return [
    ...moves,
    ..._gapEdits(
      content: content,
      group: group,
      items: items,
      sorted: sorted,
    ),
  ]..sort((a, b) => a.range.offset.compareTo(b.range.offset));
}

/// Whether a blank line goes between [a] and [b], after the sort: between two
/// groups, or around a long item. In a group, former neighbours keep their gap.
bool _blankBetween({
  required Declaration a,
  required Declaration b,
  required String content,
  required String Function(Declaration) group,
  required List<Declaration> items,
}) {
  bool isShort(Declaration item) {
    return !content.substring(item.offset, item.end).contains('\n');
  }

  if (!isShort(a) || !isShort(b) || group(a) != group(b)) return true;
  final first = items.indexOf(a) < items.indexOf(b) ? a : b;
  final second = first == a ? b : a;
  if (items.indexOf(second) - items.indexOf(first) == 1) {
    return '\n'.allMatches(content.substring(first.end, second.offset)).length > 1;
  }
  return !_isVariable(a) || !_isVariable(b);
}

/// The edit that puts one blank line or none in [gap]. Null when the gap is
/// not only whitespace, or when it is right.
Edit? _gapEdit(
  String content,
  SourceRange gap,
  bool blank,
) {
  final text = content.substring(gap.offset, gap.end);
  if (text.trim().isNotEmpty || !text.contains('\n')) return null;
  final indent = text.substring(text.lastIndexOf('\n') + 1);
  final wanted = '${blank ? '\n\n' : '\n'}$indent';
  if (text == wanted) return null;
  return Edit(range: gap, text: wanted);
}

/// The edits of the whitespace between the sorted items.
List<Edit> _gapEdits({
  required String content,
  required String Function(Declaration) group,
  required List<Declaration> items,
  required List<Declaration> sorted,
}) {
  return [
    for (var i = 1; i < items.length; i++)
      ?_gapEdit(
        content,
        SourceRange(
          items[i - 1].end,
          items[i].offset - items[i - 1].end,
        ),
        _blankBetween(
          a: sorted[i - 1],
          b: sorted[i],
          content: content,
          group: group,
          items: items,
        ),
      ),
  ];
}

/// Whether [item] declares variables: only they make a group without blank
/// lines.
bool _isVariable(Declaration item) {
  return item is FieldDeclaration || item is TopLevelVariableDeclaration;
}

/// The last token before [item], its doc and its annotations: comment tokens
/// are not in the list of tokens, annotations are.
Token? _tokenBefore(Declaration item) {
  final first = item.metadata.isEmpty ? item.firstTokenAfterCommentAndMetadata : item.metadata.first.beginToken;
  return first.previous;
}
