/// The quick fix of [SortedFunctions]: it sorts the functions by name.
library;

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';

import '../edit.dart';
import '../rules/sorted_functions.dart';
import 'reorder.dart';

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
  CorrectionApplicability get applicability {
    return CorrectionApplicability.singleLocation;
  }

  @override
  FixKind get fixKind {
    return _kind;
  }

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final function = node.thisOrAncestorOfType<MethodDeclaration>() ?? node.thisOrAncestorOfType<FunctionDeclaration>();
    final container = function?.parent;
    if (container == null) return;
    final edits = sortFunctionsEdits(container, unitResult.content);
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

/// The edits that sort the functions of [container], with docs and
/// annotations. Null when a plain comment is before a function: it would stay.
List<Edit>? sortFunctionsEdits(
  AstNode container,
  String content,
) {
  final functions = functionsOf(container);
  return reorderEdits(
    content: content,
    group: groupOf,
    items: functions,
    sorted: sortedFunctions(functions),
  );
}
