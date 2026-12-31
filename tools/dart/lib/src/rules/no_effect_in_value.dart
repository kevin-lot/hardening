/// Checks the rule prompts-export/apply-guidelines-generated/rules/no-effect-in-value.md of
/// Hardening.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';

/// No `++`, `--` or assignment inside an argument or a calculation: a move of
/// the value then changes the result, with no error.
// hardening-rule: no-effect-in-value
class NoEffectInValue extends AnalysisRule {
  NoEffectInValue()
    : super(
        description: 'A value does not change a variable.',
        name: 'no_effect_in_value',
      );

  static const code = LintCode(
    'no_effect_in_value',
    "This '{0}' changes a variable inside a value.",
    correctionMessage: 'Try writing the change on its own line, before or after.',
  );

  @override
  LintCode get diagnosticCode {
    return code;
  }

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final visitor = _Visitor(this, context);
    registry
      ..addAssignmentExpression(this, visitor)
      ..addPatternAssignment(this, visitor)
      ..addPostfixExpression(this, visitor)
      ..addPrefixExpression(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(
    this.rule,
    this.context,
  );

  final RuleContext context;
  final AnalysisRule rule;

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    _check(node, node.operator);
  }

  @override
  void visitPatternAssignment(PatternAssignment node) {
    _check(node, node.equals);
  }

  @override
  void visitPostfixExpression(PostfixExpression node) {
    if (node.operator.type == TokenType.BANG) return;
    _check(node, node.operator);
  }

  @override
  void visitPrefixExpression(PrefixExpression node) {
    if (_isStep(node.operator)) _check(node, node.operator);
  }

  void _check(
    Expression node,
    Token operator,
  ) {
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(
      content: unit.content,
      path: unit.file.path,
    )) {
      return;
    }
    final whole = _withParentheses(node);
    if (_isWholeStep(whole)) return;
    if (!_isInArgument(whole) && _isPlainStore(whole, operator)) return;
    rule.reportAtToken(operator, arguments: [operator.lexeme]);
  }
}

/// Whether [node] is a part of an argument. The body of a function in an
/// argument is not: it runs later.
bool _isInArgument(AstNode node) {
  for (AstNode? parent = node.parent; parent != null && parent is! FunctionBody; parent = parent.parent) {
    if (parent is ArgumentList) return true;
  }
  return false;
}

/// Whether [operator] stores a value that the code gives as it is to another
/// variable or to the caller: `a = b = c`. `??=` makes a value one time.
bool _isPlainStore(
  AstNode node,
  Token operator,
) {
  if (operator.type == TokenType.QUESTION_QUESTION_EQ) return true;
  if (operator.type != TokenType.EQ) return false;
  return switch (node.parent) {
    AssignmentExpression(operator: Token(:final type)) =>
      type == TokenType.EQ || type == TokenType.QUESTION_QUESTION_EQ,
    ConstructorFieldInitializer() ||
    PatternAssignment() ||
    PatternVariableDeclaration() ||
    ReturnStatement() ||
    VariableDeclaration() ||
    YieldStatement() => true,
    _ => false,
  };
}

bool _isStep(Token operator) {
  return operator.type == TokenType.PLUS_PLUS || operator.type == TokenType.MINUS_MINUS;
}

/// Whether no code reads the value of [node]: a statement, the update of a
/// loop, a part of a cascade, or the whole body of a function.
bool _isWholeStep(AstNode node) {
  return switch (node.parent) {
    CascadeExpression(:final cascadeSections) => cascadeSections.contains(node),
    ExpressionFunctionBody() || ExpressionStatement() => true,
    ForPartsWithExpression(:final initialization, :final updaters) => node == initialization || updaters.contains(node),
    ForParts(:final updaters) => updaters.contains(node),
    _ => false,
  };
}

/// [node] with the parentheses around it.
AstNode _withParentheses(AstNode node) {
  var whole = node;
  for (AstNode? parent = node.parent; parent is ParenthesizedExpression; parent = parent.parent) {
    whole = parent;
  }
  return whole;
}
