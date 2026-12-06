/// Edits that put declarations in a new order, each in the place of another.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/source/source_range.dart';

/// The edits that put each of [sorted] in the place of the item of [items] at
/// its index. Null when a plain comment would stay in its place.
List<(SourceRange, String)>? reorderEdits(
  List<Declaration> items,
  List<Declaration> sorted,
  String content,
) {
  for (final item in items) {
    // The token before the first one of the file ends before the file.
    final start = _tokenBefore(item).end.clamp(0, item.offset);
    final gap = content.substring(start, item.offset);
    if (gap.contains('//') || gap.contains('/*')) return null;
  }
  final moves = [
    for (var i = 0; i < items.length; i++)
      if (items[i] != sorted[i])
        (
          SourceRange(items[i].offset, items[i].length),
          content.substring(sorted[i].offset, sorted[i].end),
        ),
  ];
  if (moves.isEmpty) return moves;
  return [...moves, ..._gapEdits(items, sorted, content)]
    ..sort((a, b) => a.$1.offset.compareTo(b.$1.offset));
}

/// Whether [a] and [b] were neighbours in [items] with no blank line between
/// them, in any order.
bool _closeNeighbours(
  Declaration a,
  Declaration b,
  List<Declaration> items,
  String content,
) {
  final first = items.indexOf(a) < items.indexOf(b) ? a : b;
  final second = first == a ? b : a;
  if (items.indexOf(second) - items.indexOf(first) != 1) return false;
  final gap = content.substring(first.end, second.offset);
  return '\n'.allMatches(gap).length < 2;
}

/// The edit that puts one blank line or none in [gap]. Null when the gap is
/// not only whitespace, or when it is right.
(SourceRange, String)? _gapEdit(String content, SourceRange gap, bool blank) {
  final text = content.substring(gap.offset, gap.end);
  if (text.trim().isNotEmpty || !text.contains('\n')) return null;
  final indent = text.substring(text.lastIndexOf('\n') + 1);
  final wanted = '${blank ? '\n\n' : '\n'}$indent';
  if (text == wanted) return null;
  return (gap, wanted);
}

/// The edits of the whitespace between the sorted items: one blank line, but
/// none between two short former neighbours that had none.
List<(SourceRange, String)> _gapEdits(
  List<Declaration> items,
  List<Declaration> sorted,
  String content,
) {
  bool isShort(Declaration item) =>
      !content.substring(item.offset, item.end).contains('\n');
  return [
    for (var i = 1; i < items.length; i++)
      ?_gapEdit(
        content,
        SourceRange(items[i - 1].end, items[i].offset - items[i - 1].end),
        !isShort(sorted[i - 1]) ||
            !isShort(sorted[i]) ||
            !_closeNeighbours(sorted[i - 1], sorted[i], items, content),
      ),
  ];
}

/// The last token before [item], its doc and its annotations: comment tokens
/// are not in the list of tokens, annotations are.
Token _tokenBefore(Declaration item) {
  final first = item.metadata.isEmpty
      ? item.firstTokenAfterCommentAndMetadata
      : item.metadata.first.beginToken;
  return first.previous!;
}
