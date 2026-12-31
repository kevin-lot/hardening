/// The quick fix of [FunctionBodyForm]: it writes the block of a function, or
/// the short form of a callback.
library;

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';

import '../edit.dart';
import '../rules/function_body.dart';

/// The first tokens of a value that Dart reads as something else at the start
/// of a statement.
const _statementStarts = {'switch', '{'};

/// Writes the form that the rule asks for.
class WriteFunctionBody extends ResolvedCorrectionProducer {
  WriteFunctionBody({required super.context});

  static const _kind = FixKind(
    'hardening.fix.writeFunctionBody',
    DartFixKindPriority.standard,
    'Write the form of Hardening',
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
    final body = node.thisOrAncestorOfType<FunctionBody>();
    if (body == null) return;
    final edits = functionBodyEdits(body, unitResult.content);
    await builder.addDartFileEdit(
      file,
      (builder) {
        for (final edit in edits) {
          builder.addSimpleReplacement(edit.range, edit.text);
        }
      },
    );
  }
}

/// The edits that give [body] its form. Empty when it has it, or when only a
/// person can write it.
List<Edit> functionBodyEdits(
  FunctionBody body,
  String content,
) {
  return switch (body) {
    BlockFunctionBody() => _shortEdits(body, content),
    ExpressionFunctionBody() when hasName(body) => _blockEdits(body, content),
    _ => const [],
  };
}

List<Edit> _blockEdits(
  ExpressionFunctionBody body,
  String content,
) {
  final value = body.expression;
  final start = body.functionDefinition;
  final semicolon = body.semicolon;
  if (semicolon == null) return const [];
  if (semicolon.precedingComments != null) return const [];
  final word = _firstWord(body);
  if (word == null) return const [];
  if (word.isEmpty && _statementStarts.contains(value.beginToken.lexeme)) {
    return const [];
  }
  final indent = _indentAt(content, start.offset);
  final comments = content.substring(start.end, value.offset).trim();
  final lines = [if (comments.isNotEmpty) comments, '$word${content.substring(value.offset, value.end)};'];
  return [
    Edit(
      range: SourceRange(
        start.offset,
        semicolon.end - start.offset,
      ),
      text: '{\n$indent  ${lines.join('\n$indent  ')}\n$indent}',
    ),
  ];
}

/// The first word of the statement that gives the value of [body]. Null when
/// it depends on a type that the text does not give.
String? _firstWord(ExpressionFunctionBody body) {
  final value = body.expression;
  if (value is ThrowExpression) return '';
  final parent = body.parent;
  final function = parent is FunctionExpression ? parent.parent : parent;
  final (type, isSetter, name) = switch (function) {
    FunctionDeclaration(:final isSetter, :final name, :final returnType) => (returnType, isSetter, name.lexeme),
    MethodDeclaration(:final isSetter, :final name, :final returnType) => (returnType, isSetter, name.lexeme),
    _ => (null, false, ''),
  };
  if (isSetter || name == '[]=' || type?.toSource() == 'void') return '';
  if (!body.isAsynchronous || type?.toSource() != 'Future<void>') {
    return 'return ';
  }
  // `=>` waits for a future, and a statement does not: only an `await` tells
  // that the value is not one.
  final last = value is AssignmentExpression ? value.rightHandSide : value;
  return last is AwaitExpression ? '' : null;
}

/// The spaces at the start of the line of [offset].
String _indentAt(
  String content,
  int offset,
) {
  final start = offset == 0 ? 0 : content.lastIndexOf('\n', offset - 1) + 1;
  return content.substring(start, offset).replaceAll(RegExp(r'\S.*'), '');
}

/// Whether the short form of [callback] can hold the code after it, as the next
/// `..` of a cascade.
bool _needsParentheses(FunctionExpression callback) {
  return switch (callback.parent) {
    ArgumentList() ||
    ExpressionFunctionBody() ||
    ListLiteral() ||
    MapLiteralEntry() ||
    NamedArgument() ||
    ParenthesizedExpression() ||
    ReturnStatement() ||
    VariableDeclaration() => false,
    AssignmentExpression(:final parent) => parent is! ExpressionStatement,
    _ => true,
  };
}

List<Edit> _shortEdits(
  BlockFunctionBody body,
  String content,
) {
  final callback = body.parent;
  final value = returnedValue(body);
  if (value == null || callback is! FunctionExpression) return const [];
  final Token(:offset) = body.block.leftBracket;
  final short = '=> ${content.substring(value.offset, value.end)}';
  final range = SourceRange(offset, body.end - offset);
  if (!_needsParentheses(callback)) return [Edit(range: range, text: short)];
  return [
    Edit(
      range: SourceRange(callback.offset, 0),
      text: '(',
    ),
    Edit(range: range, text: '$short)'),
  ];
}
