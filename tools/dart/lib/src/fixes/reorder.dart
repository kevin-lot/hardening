/// Edits that put declarations in a new order, each in the place of another.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/source/source_range.dart';

/// The edits that put each of [sorted], with its doc, in the place of the item
/// of [items] at its index. Null when a plain comment would stay in its place.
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
  return [
    for (var i = 0; i < items.length; i++)
      if (items[i] != sorted[i])
        (
          SourceRange(items[i].offset, items[i].length),
          content.substring(sorted[i].offset, sorted[i].end),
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
