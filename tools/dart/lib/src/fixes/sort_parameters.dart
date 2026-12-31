/// The quick fix of [SortedParameters]: it sorts the named parameters.
library;

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';

import '../edit.dart';
import '../rules/sorted_parameters.dart';

/// Sorts the named parameters of the list that holds the diagnostic.
class SortParameters extends ResolvedCorrectionProducer {
  SortParameters({required super.context});

  static const _kind = FixKind(
    'hardening.fix.sortParameters',
    DartFixKindPriority.standard,
    'Sort the named parameters',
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
    final list = node.thisOrAncestorOfType<FormalParameterList>();
    if (list == null) return;
    final edits = sortParametersEdits(list, unitResult.content);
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

/// The edits that sort the named parameters of [list]. Null when the list
/// has a comment: it would not move.
List<Edit>? sortParametersEdits(
  FormalParameterList list,
  String content,
) {
  final text = content.substring(list.offset, list.end);
  if (text.contains('//') || text.contains('/*')) return null;
  final named = namedParameters(list);
  final sorted = sortedParameters(list);
  return [
    for (var i = 0; i < named.length; i++)
      if (named[i] != sorted[i])
        Edit(
          range: SourceRange(named[i].offset, named[i].length),
          text: content.substring(sorted[i].offset, sorted[i].end),
        ),
  ];
}
