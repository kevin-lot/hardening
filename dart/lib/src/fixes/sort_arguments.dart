/// The quick fix of [SortedArguments]: it sorts the named arguments.
library;

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';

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
  CorrectionApplicability get applicability =>
      CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => _kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final list = node.thisOrAncestorOfType<ArgumentList>();
    if (list == null) return;
    final edits = sortEdits(list, unitResult.content);
    if (edits == null) return;
    await builder.addDartFileEdit(file, (builder) {
      for (final (range, text) in edits) {
        builder.addSimpleReplacement(range, text);
      }
    });
  }
}

/// The replacements that sort the named arguments of [list]: each named
/// argument takes the place of another. Null when a comment is in the list.
List<(SourceRange, String)>? sortEdits(ArgumentList list, String content) {
  // A comment belongs to the argument near it: moving one without the
  // other would mislead.
  for (
    var token = list.leftParenthesis;
    token != list.rightParenthesis;
    token = token.next!
  ) {
    if (token.next!.precedingComments != null) return null;
  }
  final named = namedArguments(list);
  final sorted = sortedArguments(list);
  return [
    for (var i = 0; i < named.length; i++)
      if (named[i] != sorted[i])
        (
          SourceRange(named[i].offset, named[i].length),
          content.substring(sorted[i].offset, sorted[i].end),
        ),
  ];
}
