/// The quick fix of [SortedArguments]: it sorts the named arguments.
library;

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';

import '../edit.dart';
import '../rules/sorted_arguments.dart';

/// Sorts the named arguments of the list that holds the diagnostic.
class SortArguments extends ResolvedCorrectionProducer {
  SortArguments({required super.context});

  static const _kind = FixKind(
    'hardening.fix.sortArguments',
    DartFixKindPriority.standard,
    'Sort the named arguments',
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
    final list = node.thisOrAncestorOfType<ArgumentList>();
    if (list == null) return;
    final edits = sortEdits(list, unitResult.content);
    if (edits == null) return;
    await builder.addDartFileEdit(
      file,
      (builder) {
        for (final Edit(:range, :text) in edits) {
          builder.addSimpleReplacement(range, text);
        }
      },
    );
  }
}

/// The edits that sort the named arguments of [list], with their comments.
/// Null when a comment is at the end of a line: it would not move.
List<Edit>? sortEdits(
  ArgumentList list,
  String content,
) {
  if (!isSortable(list)) return null;
  final comments = _commentsAbove(list, content);
  if (comments == null) return null;
  int start(Argument argument) {
    return comments[argument] ?? argument.offset;
  }

  final named = namedArguments(list);
  final sorted = sortedArguments(list);
  return [
    for (var i = 0; i < named.length; i++)
      if (named[i] != sorted[i])
        Edit(
          range: SourceRange(
            start(named[i]),
            named[i].end - start(named[i]),
          ),
          text: content.substring(start(sorted[i]), sorted[i].end),
        ),
  ];
}

/// The offset of the comments on the lines above an argument, for each argument
/// that has some. Null when a comment of the list belongs to no argument.
Map<Argument, int>? _commentsAbove(
  ArgumentList list,
  String content,
) {
  final offsets = <Argument, int>{};
  final end = list.rightParenthesis.next;
  for (var token = list.leftParenthesis.next; token != null && token != end; token = token.next) {
    final comment = token.precedingComments;
    if (comment == null) continue;
    if (_isInside(list, token)) continue;
    final argument = _startingAt(list, token);
    // A comment at the end of a line belongs to the code before it.
    if (argument == null) return null;
    final before = content.substring(token.previous?.end ?? 0, comment.offset);
    if (!before.contains('\n')) return null;
    offsets[argument] = comment.offset;
  }
  return offsets;
}

/// Whether [token] is inside an argument of [list], after its first token:
/// a comment there moves with the argument.
bool _isInside(
  ArgumentList list,
  Token token,
) {
  return list.arguments.any((argument) => token.offset > argument.offset && token.end <= argument.end);
}

/// The argument of [list] that starts with [token].
Argument? _startingAt(
  ArgumentList list,
  Token token,
) {
  for (final argument in list.arguments) {
    if (argument.beginToken == token) return argument;
  }
  return null;
}
