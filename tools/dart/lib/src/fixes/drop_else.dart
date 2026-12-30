/// The quick fix of [NoElse]: it removes the `else` after a branch that
/// leaves.
library;

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';

import '../edit.dart';
import '../rules/no_else.dart';

/// The indent of one level: the one of `dart format`.
const _indent = '  ';

/// Removes the `else`: its statements follow the `if`, one level out.
class DropElse extends ResolvedCorrectionProducer {
  DropElse({required super.context});

  static const _kind = FixKind(
    'hardening.fix.dropElse',
    DartFixKindPriority.standard,
    "Remove the 'else'",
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
    final statement = node.thisOrAncestorOfType<IfStatement>();
    if (statement == null) return;
    final edit = dropElseEdit(statement, unitResult.content);
    if (edit == null) return;
    await builder.addDartFileEdit(file, (builder) {
      builder.addSimpleReplacement(edit.range, edit.text);
    });
  }
}

/// The replacement that removes the `else` of [statement]. Null when the
/// `if` branch does not leave, or when a comment is next to the `else`.
Edit? dropElseEdit(IfStatement statement, String content) {
  final otherwise = statement.elseStatement;
  final keyword = statement.elseKeyword;
  if (otherwise == null || keyword == null) return null;
  if (statement.parent is! Block) return null;
  if (!leaves(statement.thenStatement)) return null;
  final then = statement.thenStatement;
  final around =
      content.substring(then.end, keyword.offset) +
      content.substring(keyword.end, otherwise.offset);
  if (around.trim().isNotEmpty) return null;
  final lineStart = content.lastIndexOf('\n', statement.offset - 1) + 1;
  final indent = content
      .substring(lineStart, statement.offset)
      .replaceAll(RegExp(r'\S.*'), '');
  final range = SourceRange(then.end, statement.end - then.end);
  if (otherwise is! Block) {
    return Edit(
      range: range,
      text: '\n$indent${content.substring(otherwise.offset, otherwise.end)}',
    );
  }
  final inside = content.substring(
    otherwise.leftBracket.end,
    otherwise.rightBracket.offset,
  );
  final lines = inside.split('\n');
  // The line of `{` and the line of `}` hold no statement.
  while (lines.isNotEmpty && lines.first.trim().isEmpty) {
    lines.removeAt(0);
  }
  while (lines.isNotEmpty && lines.last.trim().isEmpty) {
    lines.removeLast();
  }
  final moved = [
    for (final line in lines)
      if (line.trim().isEmpty)
        '\n'
      else
        '\n${line.startsWith(_indent) ? line.substring(_indent.length) : line}',
  ];
  return Edit(range: range, text: moved.join());
}
