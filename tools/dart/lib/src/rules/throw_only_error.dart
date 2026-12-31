/// Checks the rule prompts-export/apply-guidelines-generated/rules/typed-errors.md of Hardening for
/// the values that the code throws.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../error_type.dart';
import '../generated.dart';

/// Only an `Error` is thrown, for a bug: the caller reads the other failures
/// in a `Result`. A test can throw what a library throws.
// hardening-rule: typed-errors
class ThrowOnlyError extends AnalysisRule {
  ThrowOnlyError()
    : super(
        description: 'Only an Error is thrown.',
        name: 'throw_only_error',
      );

  static const code = LintCode(
    'throw_only_error',
    'Only an Error is thrown, for a bug: the caller cannot see this failure.',
    correctionMessage: 'Try to return a Result with a Failure.',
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
      ..addInstanceCreationExpression(this, visitor)
      ..addMethodInvocation(this, visitor)
      ..addThrowExpression(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(
    this.rule,
    this.context,
  );

  final RuleContext context;
  final AnalysisRule rule;

  /// `Future.error(value)` and `Stream.error(value)`.
  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final constructor = node.constructorName;
    if (constructor.name?.name != 'error') return;
    final type = constructor.type.type;
    if (type == null) return;
    if (type.isDartAsyncFuture || type.isDartAsyncStream) {
      _checkFirst(node.argumentList);
    }
  }

  /// `Error.throwWithStackTrace(value, …)`, `completer.completeError(value)`
  /// and `controller.addError(value)`.
  @override
  void visitMethodInvocation(MethodInvocation node) {
    final throws = switch (node.methodName.name) {
      // Any class can have a method with one of these names.
      'addError' || 'completeError' => _takesErrors(node.realTarget?.staticType),
      'throwWithStackTrace' => true,
      _ => false,
    };
    if (throws) _checkFirst(node.argumentList);
  }

  @override
  void visitThrowExpression(ThrowExpression node) {
    _check(node.expression);
  }

  void _check(Expression value) {
    final type = value.staticType;
    if (type == null || type is InvalidType || isError(type)) return;
    final unit = context.currentUnit;
    if (unit == null || context.isInTestDirectory) return;
    if (isGenerated(
      content: unit.content,
      path: unit.file.path,
    )) {
      return;
    }
    rule.reportAtNode(value);
  }

  void _checkFirst(ArgumentList list) {
    final value = list.arguments.firstOrNull?.argumentExpression;
    if (value != null) _check(value);
  }
}

/// Whether [type] is a `Completer` or a sink of `dart:async`, such as a
/// `StreamController`.
bool _takesErrors(DartType? type) {
  if (type is! InterfaceType) return false;
  return [type, ...type.allSupertypes].any(
    (each) =>
        each.element.library.isDartAsync && (each.element.name == 'Completer' || each.element.name == 'EventSink'),
  );
}
