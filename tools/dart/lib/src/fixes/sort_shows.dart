/// The quick fix of [SortedShows]: it sorts the imports of one library.
library;

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';

import '../edit.dart';
import '../rules/sorted_shows.dart';
import '../shows.dart';

/// Sorts the group of directives that holds the diagnostic.
class SortShows extends ResolvedCorrectionProducer {
  SortShows({required super.context});

  static const _kind = FixKind(
    'hardening.fix.sortShows',
    DartFixKindPriority.standard,
    'Sort the imports of this library by name',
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
    for (final group in showGroups(unit)) {
      if (!group.contains(directive)) continue;
      final edits = sortShowsEdits(group, unitResult.content);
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
}

/// The edits that sort the names of [group]: its directives differ only by
/// their name. Null when a comment is near one of them: it would not move.
List<Edit>? sortShowsEdits(
  List<NamespaceDirective> group,
  String content,
) {
  if (group.any((directive) => _hasComment(directive, content))) return null;
  if (group.any((directive) => directive.metadata.isNotEmpty)) return null;
  final names = [for (final directive in group) ...shownNames(directive)];
  final sorted = sortedNames(names);
  return [
    for (var i = 0; i < names.length; i++)
      if (names[i] != sorted[i])
        Edit(
          range: SourceRange(names[i].offset, names[i].length),
          text: sorted[i].name,
        ),
  ];
}

/// Whether a comment is on the line above [directive], inside it, or after it
/// on its line. A blank line separates a comment from the directive.
bool _hasComment(
  NamespaceDirective directive,
  String content,
) {
  final start = directive.firstTokenAfterCommentAndMetadata.offset;
  final above = content.substring(0, start).split('\n');
  final after = content.substring(directive.end).split('\n').first;
  final aboveLine = above.length > 1 ? above[above.length - 2] : '';
  if (RegExp(r'^\s*(//|/\*)|\*/\s*$').hasMatch(aboveLine)) return true;
  return [above.last, content.substring(start, directive.end), after].any(RegExp(r'//|/\*').hasMatch);
}
