/// The quick fix of [OneImport]: it writes one directive for each name.
library;

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';

import '../edit.dart';
import '../rules/one_import.dart';
import '../shows.dart';

/// Splits the directive that holds the diagnostic.
class SplitImport extends ResolvedCorrectionProducer {
  SplitImport({required super.context});

  static const _kind = FixKind(
    'hardening.fix.splitImport',
    DartFixKindPriority.standard,
    'Write one directive for each name',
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
    final directive = node.thisOrAncestorOfType<NamespaceDirective>();
    if (directive == null) return;
    final edit = splitImportEdit(directive, unitResult.content);
    if (edit == null) return;
    await builder.addDartFileEdit(
      file,
      (builder) {
        builder.addSimpleReplacement(edit.range, edit.text);
      },
    );
  }
}

/// The replacement of [directive] by one for each name. Null with one name, or
/// with a comment or an annotation: the new directives would not have it.
Edit? splitImportEdit(
  NamespaceDirective directive,
  String content,
) {
  final names = shownNames(directive);
  if (names.length < 2) return null;
  if (directive is ImportDirective && directive.deferredKeyword != null) {
    return null;
  }
  if (directive.metadata.isNotEmpty) return null;
  final start = directive.firstTokenAfterCommentAndMetadata.offset;
  if (_hasComment(directive)) return null;
  if (_hasIgnore(
    content,
    end: directive.end,
    start: start,
  )) {
    return null;
  }
  final before = content.substring(start, names.first.offset);
  return Edit(
    range: SourceRange(start, directive.end - start),
    text: [for (final name in sortedNames(names)) '$before${name.name};'].join('\n'),
  );
}

/// Whether a comment is between two tokens of [directive].
bool _hasComment(NamespaceDirective directive) {
  var token = directive.firstTokenAfterCommentAndMetadata;
  while (token != directive.endToken) {
    final next = token.next;
    if (next == null) return false;
    if (next.precedingComments != null) return true;
    token = next;
  }
  return false;
}

/// Whether an `ignore` comment applies to the lines from [start] to [end]: it
/// is on the line above, or after the directive.
bool _hasIgnore(
  String content, {
  required int end,
  required int start,
}) {
  final ignore = RegExp(r'//\s*ignore:');
  final above = content.substring(0, start).trimRight().split('\n').last;
  final after = content.substring(end).split('\n').first;
  return ignore.hasMatch(above) || ignore.hasMatch(after);
}
