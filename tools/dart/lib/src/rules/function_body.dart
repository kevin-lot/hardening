/// Checks the rule prompts-export/apply-guidelines-generated/rules/function-body.md of Hardening.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';

/// A function with a name has a block, and a callback with only a `return` has
/// the short form.
// hardening-rule: function-body
class FunctionBodyForm extends MultiAnalysisRule {
  FunctionBodyForm()
    : super(
        description: 'A block for a name, the short form for a callback.',
        name: 'function_body',
      );

  static const blockCode = LintCode(
    'function_body',
    'A function with a name has a block, not a body after `=>`.',
    correctionMessage: 'Try to write a block with a return.',
  );

  static const shortCode = LintCode(
    'function_body',
    'A callback with only a `return` has the short form.',
    correctionMessage: 'Try to write the value after `=>`.',
  );

  @override
  List<DiagnosticCode> get diagnosticCodes {
    return [blockCode, shortCode];
  }

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final visitor = _Visitor(this, context);
    registry
      ..addBlockFunctionBody(this, visitor)
      ..addExpressionFunctionBody(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(
    this.rule,
    this.context,
  );

  final RuleContext context;
  final FunctionBodyForm rule;

  bool get _isGenerated {
    final unit = context.currentUnit;
    if (unit == null) return true;
    return isGenerated(
      content: unit.content,
      path: unit.file.path,
    );
  }

  @override
  void visitBlockFunctionBody(BlockFunctionBody node) {
    if (_isGenerated || returnedValue(node) == null) return;
    rule.reportAtToken(
      formToken(node),
      diagnosticCode: FunctionBodyForm.shortCode,
    );
  }

  @override
  void visitExpressionFunctionBody(ExpressionFunctionBody node) {
    if (_isGenerated || !hasName(node)) return;
    rule.reportAtToken(
      formToken(node),
      diagnosticCode: FunctionBodyForm.blockCode,
    );
  }
}

/// The token that tells the form of [body]: its `{` or its `=>`.
Token formToken(FunctionBody body) {
  return switch (body) {
    BlockFunctionBody() => body.block.leftBracket,
    ExpressionFunctionBody() => body.functionDefinition,
    _ => body.beginToken,
  };
}

/// Whether the function of [body] has a name: it is not a callback.
bool hasName(FunctionBody body) {
  final parent = body.parent;
  return parent is! FunctionExpression || parent.parent is FunctionDeclaration;
}

/// The value of a callback whose block has only a `return`. Null for the other
/// functions, and for a block with a comment.
Expression? returnedValue(BlockFunctionBody body) {
  if (hasName(body) || body.star != null) return null;
  final statement = body.block.statements.singleOrNull;
  if (statement is! ReturnStatement) return null;
  final value = statement.expression;
  if (value == null) return null;
  final outside = [statement.returnKeyword, value.beginToken, statement.semicolon, body.block.rightBracket];
  if (outside.any(_hasComment)) return null;
  return value;
}

bool _hasComment(Token token) {
  return token.precedingComments != null;
}
