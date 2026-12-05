/// The quick fix of [SortedFunctions]: it sorts the functions by name.
library;

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';

import '../rules/sorted_functions.dart';

/// Sorts the functions of the file or of the class that holds the
/// diagnostic.
class SortFunctions extends ResolvedCorrectionProducer {
  SortFunctions({required super.context});

  static const _kind = FixKind(
    'hardening.fix.sortFunctions',
    DartFixKindPriority.standard,
    'Sort the functions',
  );

  @override
  CorrectionApplicability get applicability =>
      CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => _kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final function =
        node.thisOrAncestorOfType<MethodDeclaration>() ??
        node.thisOrAncestorOfType<FunctionDeclaration>();
    final container = function?.parent;
    if (container == null) return;
    final edits = sortFunctionsEdits(container, unitResult.content);
    if (edits == null) return;
    await builder.addDartFileEdit(file, (builder) {
      for (final (range, text) in edits) {
        builder.addSimpleReplacement(range, text);
      }
    });
  }
}

/// The replacements that sort the functions of [container]: each function
/// takes the place of another, with its doc and annotations. Null when a
/// comment that is not a doc is just before a function: it would stay.
List<(SourceRange, String)>? sortFunctionsEdits(
  AstNode container,
  String content,
) {
  final functions = functionsOf(container);
  for (final function in functions) {
    // The token before the first one of the file ends before the file.
    final start = _tokenBefore(function).end.clamp(0, function.offset);
    final gap = content.substring(start, function.offset);
    if (gap.contains('//') || gap.contains('/*')) return null;
  }
  final sorted = sortedFunctions(functions);
  return [
    for (var i = 0; i < functions.length; i++)
      if (functions[i] != sorted[i])
        (
          SourceRange(functions[i].offset, functions[i].length),
          content.substring(sorted[i].offset, sorted[i].end),
        ),
  ];
}

/// The last token before [function], its doc and its annotations: comment
/// tokens are not in the list of tokens, annotations are.
Token _tokenBefore(Declaration function) {
  final first = function.metadata.isEmpty
      ? function.firstTokenAfterCommentAndMetadata
      : function.metadata.first.beginToken;
  return first.previous!;
}
