/// The quick fix of [DeclarationOrder]: it puts the declarations in order.
library;

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';

import '../rules/declaration_order.dart';
import 'reorder.dart';

/// The edits that order the declarations of [container]. Null when a plain
/// comment is before a declaration: it would stay.
List<(SourceRange, String)>? orderDeclarationsEdits(
  AstNode container,
  String content,
) {
  final items = declarationsOf(container);
  return reorderEdits(
    items,
    orderedDeclarations(container),
    content,
    group: (item) => declarationGroup(container, item),
  );
}

/// Orders the declarations of the file or of the class that holds the
/// diagnostic.
class OrderDeclarations extends ResolvedCorrectionProducer {
  OrderDeclarations({required super.context});

  static const _kind = FixKind(
    'hardening.fix.orderDeclarations',
    DartFixKindPriority.standard,
    'Order the declarations',
  );

  @override
  CorrectionApplicability get applicability =>
      CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => _kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final declaration = node.thisOrAncestorOfType<Declaration>();
    final container = declaration?.parent;
    if (container == null) return;
    final edits = orderDeclarationsEdits(container, unitResult.content);
    if (edits == null) return;
    await builder.addDartFileEdit(file, (builder) {
      for (final (range, text) in edits) {
        builder.addSimpleReplacement(range, text);
      }
    });
  }
}
