/// The quick fix of [OneArgumentPerLine]: it puts or removes the comma after the last item of a list.
library;

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';

import '../edit.dart';
import '../rules/one_argument_per_line.dart';
import '../rules/short_comments.dart';

/// The lists of arguments and of parameters of a code.
class CommaLists extends RecursiveAstVisitor<void> {
  final found = <AstNode>[];

  @override
  void visitArgumentList(ArgumentList node) {
    found.add(node);
    super.visitArgumentList(node);
  }

  @override
  void visitFormalParameterList(FormalParameterList node) {
    found.add(node);
    super.visitFormalParameterList(node);
  }
}

/// Puts or removes the last comma. The formatter then gives the lines.
class WriteLastComma extends ResolvedCorrectionProducer {
  WriteLastComma({required super.context});

  static const _kind = FixKind(
    'hardening.fix.writeLastComma',
    DartFixKindPriority.standard,
    'Correct the last comma',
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
    final list = node.thisOrAncestorMatching((node) => node is ArgumentList || node is FormalParameterList);
    if (list == null) return;
    final edit = lastCommaEdit(list, unitResult.content);
    if (edit == null) return;
    await builder.addDartFileEdit(
      file,
      (builder) {
        builder.addSimpleReplacement(edit.range, edit.text);
      },
    );
  }
}

/// The edits that put the statement of [node] in a block, when a list of the `if` goes on more lines: Dart asks for
/// a block there.
List<Edit> ifBlockEdits(IfStatement node) {
  final then = node.thenStatement;
  if (node.elseStatement != null || then is Block) return const [];
  final lists = CommaLists();
  node.accept(lists);
  if (!lists.found.any(needsLines)) return const [];
  return [
    Edit(
      range: SourceRange(then.offset, 0),
      text: '{ ',
    ),
    Edit(
      range: SourceRange(then.end, 0),
      text: ' }',
    ),
  ];
}

/// The edit that puts or removes the last comma of [list]. Null when it is right. The rule does not report a comma to
/// remove: `dart format` puts it again in some lists that fit on one line.
Edit? lastCommaEdit(
  AstNode list,
  String content,
) {
  final last = lastItem(list);
  if (last == null) return null;
  final hasComma = hasLastComma(last);
  if (needsLines(list)) {
    return hasComma
        ? null
        : Edit(
            range: SourceRange(last.end, 0),
            text: ',',
          );
  }
  if (!hasComma || !_fitsOneLine(list, content)) return null;
  return Edit(
    range: SourceRange(
      last.end,
      content.indexOf(',', last.end) + 1 - last.end,
    ),
    text: '',
  );
}

/// Whether [list] fits on one line, at its place. An item on more lines and a comment keep the lines.
bool _fitsOneLine(
  AstNode list,
  String content,
) {
  final items = switch (list) {
    ArgumentList(:final arguments) => arguments,
    FormalParameterList(:final parameters) => parameters,
    _ => const <AstNode>[],
  };
  if (items.any((item) => content.substring(item.offset, item.end).contains('\n'))) return false;
  for (Token? token = list.beginToken; token != null && token.offset < list.end; token = token.next) {
    if (token.precedingComments != null) return false;
  }
  final start = list.offset == 0 ? 0 : content.lastIndexOf('\n', list.offset - 1) + 1;
  final rest = content.substring(list.end).split('\n').first;
  return list.offset - start + listLength(list) + 2 + rest.length <= maxCommentWidth;
}
