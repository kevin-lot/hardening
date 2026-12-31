/// The quick fix of [ShortComments]: it cuts a line that is too long.
library;

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';

import '../edit.dart';
import '../rules/short_comments.dart';

/// The start of a line that has a meaning in Markdown: a list, a title, a table, a quote, a tag.
final _marker = RegExp(r'^([-*+>] |#+ |\d+[.)] |[|@])');

/// A line of a comment: what comes before its text, and its text.
final _textLine = RegExp(r'^( *///? )(\S.*)$');

/// Cuts the comment that holds the diagnostic between two words.
class CutComment extends ResolvedCorrectionProducer {
  CutComment({required super.context});

  static const _kind = FixKind(
    'hardening.fix.cutComment',
    DartFixKindPriority.standard,
    'Cut the comment in 2 lines',
  );

  @override
  CorrectionApplicability get applicability {
    return CorrectionApplicability.singleLocation;
  }

  @override
  FixKind get fixKind {
    return _kind;
  }

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final offset = diagnosticOffset;
    if (offset == null) return;
    for (final block in commentBlocks(unit.beginToken, unit.lineInfo)) {
      if (block.first.offset != offset) continue;
      final edit = cutCommentEdit(block, unitResult.content);
      if (edit == null) return;
      await builder.addDartFileEdit(
        file,
        (builder) {
          builder.addSimpleReplacement(edit.range, edit.text);
        },
      );
    }
  }
}

/// The replacement of [block] with its text cut at the width. Null when it does not fit in 2 lines, or when a cut
/// changes its meaning.
Edit? cutCommentEdit(
  List<Token> block,
  String content,
) {
  if (countedLines(block) > maxCommentLines) return null;
  if (longestLine(block, content) <= maxCommentWidth) return null;
  final lines = commentLines(block, content);
  final texts = lines.where((line) => !isDirective(line)).toList();
  final matches = [for (final line in texts) ?_textLine.firstMatch(line)];
  final prefix = matches.firstOrNull?.group(1);
  if (prefix == null || matches.length != texts.length) return null;
  // A directive between the lines: their text is not one text.
  final start = lines.indexOf(texts.first);
  if (lines.skip(start).take(texts.length).any(isDirective)) return null;
  final bodies = [for (final match in matches) match.group(2) ?? ''];
  if (bodies.any(_marker.hasMatch)) return null;
  final cut = _wrap(prefix: prefix, text: bodies.join(' '));
  if (cut == null || cut.length > maxCommentLines) return null;
  final first = block.first.offset - (lines.first.length - lines.first.trimLeft().length);
  return Edit(
    range: SourceRange(first, block.last.end - first),
    text: [...lines.take(start), ...cut, ...lines.skip(start + texts.length)].join('\n'),
  );
}

/// [text] in lines that start with [prefix]. Null when a line would start with a sign that has a meaning.
List<String>? _wrap({
  required String prefix,
  required String text,
}) {
  if (text.contains('  ')) return null;
  final lines = <String>[];
  for (final word in text.split(' ')) {
    if (lines.isNotEmpty && lines.last.length + 1 + word.length <= maxCommentWidth) {
      lines.last = '${lines.last} $word';
      continue;
    }
    lines.add('$prefix$word');
  }
  final starts = lines.map((line) => '${line.substring(prefix.length)} ');
  if (starts.any(_marker.hasMatch) || lines.any(isDirective)) return null;
  return lines;
}
