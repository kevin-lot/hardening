/// Checks the rule prompts-export/apply-guidelines-generated/rules/typed-errors.md of Hardening for
/// the results that nobody reads.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';
import '../result.dart';
import 'no_else.dart';

/// No `Result` that nobody reads: its failure would be lost.
// hardening-rule: typed-errors
class NoIgnoredResult extends AnalysisRule {
  NoIgnoredResult()
    : super(
        description: 'No Result that nobody reads.',
        name: 'no_ignored_result',
      );

  static const code = LintCode(
    'no_ignored_result',
    'Nobody reads this Result: its failure is lost.',
    correctionMessage: 'Try a switch on the result, or return it.',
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
      ..addArgumentList(this, visitor)
      ..addAssignmentExpression(this, visitor)
      ..addCascadeExpression(this, visitor)
      ..addConstructorFieldInitializer(this, visitor)
      ..addExpressionFunctionBody(this, visitor)
      ..addExpressionStatement(this, visitor)
      ..addFieldFormalParameter(this, visitor)
      ..addForStatement(this, visitor)
      ..addListLiteral(this, visitor)
      ..addMethodInvocation(this, visitor)
      ..addRegularFormalParameter(this, visitor)
      ..addReturnStatement(this, visitor)
      ..addSetOrMapLiteral(this, visitor)
      ..addVariableDeclaration(this, visitor);
  }
}

/// Finds the next use of the variable that [value] names: a read or a write.
class _NextUse extends RecursiveAstVisitor<void> {
  _NextUse(this.value);

  /// Null when the code does not use the variable again.
  bool? isRead;

  final SimpleIdentifier value;

  /// The code runs the right side first: `saved = next(saved)`.
  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    node.rightHandSide.accept(this);
    node.leftHandSide.accept(this);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.offset <= value.offset || node.element != value.element) return;
    if (_isOutOfReach(node, value: value)) return;
    isRead ??= node.inGetterContext();
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(
    this.rule,
    this.context,
  );

  final RuleContext context;
  final AnalysisRule rule;

  /// `onPressed: save` and `unawaited(save())`.
  @override
  void visitArgumentList(ArgumentList node) {
    for (final argument in node.arguments) {
      _checkGiven(
        argument.argumentExpression,
        wanted: argument.correspondingParameter?.type,
      );
    }
  }

  /// `button.onPressed = save`.
  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    _checkGiven(
      node.rightHandSide,
      wanted: node.writeType,
    );
  }

  @override
  void visitCascadeExpression(CascadeExpression node) {
    node.cascadeSections.forEach(_checkDropped);
  }

  /// `Button() : onPressed = save`.
  @override
  void visitConstructorFieldInitializer(ConstructorFieldInitializer node) {
    final field = node.fieldName.element;
    if (field is! FieldElement) return;
    _checkGiven(node.expression, wanted: field.type);
  }

  /// `() => save()` in the place of a function that gives nothing.
  @override
  void visitExpressionFunctionBody(ExpressionFunctionBody node) {
    final wanted = _returnType(node.parent);
    if (isVoid(wanted)) {
      _checkDropped(node.expression);
      return;
    }
    _checkGiven(node.expression, wanted: wanted);
  }

  @override
  void visitExpressionStatement(ExpressionStatement node) {
    _checkDropped(node.expression);
  }

  /// `Button({this.onPressed = save})`.
  @override
  void visitFieldFormalParameter(FieldFormalParameter node) {
    _checkDefault(node);
  }

  /// `for (…; …; save())`.
  @override
  void visitForStatement(ForStatement node) {
    final parts = node.forLoopParts;
    if (parts is ForParts) parts.updaters.forEach(_checkDropped);
  }

  /// `<void Function()>[save]`.
  @override
  void visitListLiteral(ListLiteral node) {
    _checkElements(node.elements, node.staticType);
  }

  /// `save().ignore()`.
  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name != 'ignore') return;
    if (isResult(node.realTarget?.staticType)) _report(node);
  }

  /// `save().then((_) {})` and `({void Function() onPressed = save})`.
  @override
  void visitRegularFormalParameter(RegularFormalParameter node) {
    final type = node.declaredFragment?.element.type;
    if (node.name?.lexeme == '_' && isResult(type)) _report(node);
    _checkDefault(node);
  }

  /// `return save()` in a function that gives a `Future<void>`.
  @override
  void visitReturnStatement(ReturnStatement node) {
    final value = node.expression;
    if (value == null) return;
    final function = node.thisOrAncestorOfType<FunctionBody>()?.parent;
    _checkGiven(value, wanted: _returnType(function));
  }

  /// `<String, void Function()>{'save': save}`.
  @override
  void visitSetOrMapLiteral(SetOrMapLiteral node) {
    _checkElements(node.elements, node.staticType);
  }

  /// `final _ = save()` and `void Function() f = save`.
  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final value = node.initializer;
    if (value == null) return;
    if (node.name.lexeme == '_' && isResult(value.staticType)) {
      _report(node);
      return;
    }
    _checkGiven(
      value,
      wanted: node.declaredFragment?.element.type,
    );
  }

  void _checkDefault(FormalParameter node) {
    final value = node.defaultClause?.value;
    if (value == null) return;
    _checkGiven(
      value,
      wanted: node.declaredFragment?.element.type,
    );
  }

  void _checkDropped(Expression value) {
    if (value is AssignmentExpression) return;
    // The value of `await Future.wait(…)` is a list: read the type of the future.
    final source = value is AwaitExpression ? value.expression : value;
    if (isResult(source.staticType)) _report(value);
  }

  /// The last type argument of a list, a set or a map is the type of its values.
  void _checkElements(
    List<CollectionElement> elements,
    DartType? type,
  ) {
    if (type is! InterfaceType) return;
    final wanted = type.typeArguments.lastOrNull;
    for (final value in elements.expand(_values)) {
      _checkGiven(value, wanted: wanted);
    }
  }

  void _checkGiven(
    Expression value, {
    required DartType? wanted,
  }) {
    for (final branch in _branches(value)) {
      if (!dropsResult(type: branch.staticType, wanted: wanted)) continue;
      // The variable still holds the result, and its next read has its own check.
      if (isResult(branch.staticType) && _isReadLater(branch)) continue;
      _report(branch);
    }
  }

  void _report(AstNode node) {
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(
      content: unit.content,
      path: unit.file.path,
    )) {
      return;
    }
    rule.reportAtNode(node);
  }
}

/// The values that [value] can give: `a ?? b` and `c ? a : b` give two.
Iterable<Expression> _branches(Expression value) {
  return switch (value) {
    BinaryExpression(:final leftOperand, :final operator, :final rightOperand) when operator.lexeme == '??' => [
      leftOperand,
      rightOperand,
    ].expand(_branches),
    ConditionalExpression(:final elseExpression, :final thenExpression) => [
      thenExpression,
      elseExpression,
    ].expand(_branches),
    ParenthesizedExpression(:final expression) => _branches(expression),
    SwitchExpression(:final cases) => cases.map((each) => each.expression).expand(_branches),
    _ => [value],
  };
}

/// Whether the code that runs [value] never comes to [use], which is after it:
/// it returns before, or [use] is in another branch of an `if` or a `switch`.
bool _isOutOfReach(
  AstNode use, {
  required AstNode value,
}) {
  var branch = value;
  var isLeft = false;
  var parent = branch.parent;
  while (parent != null && use.offset >= parent.end) {
    branch = parent;
    parent = branch.parent;
    // The return of a closure does not leave the code around it.
    isLeft = branch is! FunctionBody && (isLeft || _returns(branch));
  }
  if (isLeft) return true;
  return switch (parent) {
    ConditionalExpression(:final thenExpression) => branch == thenExpression,
    IfElement(:final thenElement) => branch == thenElement,
    IfStatement(:final thenStatement) => branch == thenStatement,
    SwitchExpression() => branch is SwitchExpressionCase,
    SwitchStatement() => branch is SwitchMember,
    _ => false,
  };
}

/// Whether [value] is a variable or a parameter that the code reads again:
/// `await Future.any([saved, stop]); return saved;`.
bool _isReadLater(Expression value) {
  if (value is! SimpleIdentifier) return false;
  if (value.element is! LocalElement) return false;
  final next = _NextUse(value);
  value.root.accept(next);
  return next.isRead ?? false;
}

/// Whether [node] ends with a `return` or a `throw`. After a `break`, the code
/// below the loop runs.
bool _returns(AstNode node) {
  final last = switch (node) {
    Block(:final statements) => statements.lastOrNull,
    SwitchMember(:final statements) => statements.lastOrNull,
    Statement() => node,
    _ => null,
  };
  if (last is BreakStatement || last is ContinueStatement) return false;
  return last != null && leaves(last);
}

/// What [function] gives: a function, a closure or a method.
DartType? _returnType(AstNode? function) {
  return switch (function) {
    FunctionExpression() => function.declaredFragment?.element.returnType,
    MethodDeclaration() => function.declaredFragment?.element.returnType,
    _ => null,
  };
}

/// The values that [element] puts in a list, a set or a map.
Iterable<Expression> _values(CollectionElement element) {
  return switch (element) {
    Expression() => [element],
    ForElement(:final body) => _values(body),
    IfElement(:final elseElement, :final thenElement) => [thenElement, ?elseElement].expand(_values),
    MapLiteralEntry(:final value) => [value],
    _ => [],
  };
}
