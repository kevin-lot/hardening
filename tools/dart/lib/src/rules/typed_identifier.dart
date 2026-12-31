/// Checks the rule prompts-export/apply-guidelines-generated/rules/value-objects.md of Hardening
/// for the identifiers.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';

/// The types that any value of their kind can have.
const _general = {'BigInt', 'DateTime', 'Directory', 'File', 'Object', 'String', 'Uri', 'double', 'int', 'num'};

/// The name of an identifier: `id`, `podcastId`, `podcast_id`. `GRID` is not
/// one.
final _identifier = RegExp(r'(^_*(id|ID)|_(id|ID)|[a-z0-9]I[dD])$');

/// An identifier has its own type in a parameter, a return type and a field.
// hardening-rule: value-objects
class TypedIdentifier extends AnalysisRule {
  TypedIdentifier()
    : super(
        description: 'An identifier has its own type.',
        name: 'typed_identifier',
      );

  static const code = LintCode(
    'typed_identifier',
    "The identifier '{0}' has the general type '{1}'.",
    correctionMessage: 'Try an extension type.',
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
      ..addFieldDeclaration(this, visitor)
      ..addFormalParameterList(this, visitor)
      ..addFunctionDeclaration(this, visitor)
      ..addMethodDeclaration(this, visitor)
      ..addTopLevelVariableDeclaration(this, visitor);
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
  void visitFieldDeclaration(FieldDeclaration node) {
    if (_isOverride(node)) return;
    _checkVariables(node.fields);
  }

  @override
  void visitFormalParameterList(FormalParameterList node) {
    final parent = node.parent;
    if (parent is MethodDeclaration && _isOverride(parent)) return;
    // The representation of an extension type: the type has the check.
    if (parent is PrimaryConstructorDeclaration && parent.parent is ExtensionTypeDeclaration) {
      return;
    }
    for (final parameter in node.parameters) {
      // The field, or the parent class, gives the type.
      if (parameter is FieldFormalParameter || parameter is SuperFormalParameter) {
        continue;
      }
      _check(
        parameter.name,
        parameter.declaredFragment?.element.type,
      );
    }
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    _check(node.name, node.returnType?.type);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (_isOverride(node)) return;
    _check(node.name, node.returnType?.type);
  }

  @override
  void visitTopLevelVariableDeclaration(TopLevelVariableDeclaration node) {
    _checkVariables(node.variables);
  }

  void _check(
    Token? name,
    DartType? type,
  ) {
    if (name == null || !_identifier.hasMatch(name.lexeme)) return;
    if (type == null || !isGeneral(type)) return;
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(
      content: unit.content,
      path: unit.file.path,
    )) {
      return;
    }
    rule.reportAtToken(
      name,
      arguments: [name.lexeme, type.getDisplayString()],
    );
  }

  void _checkVariables(VariableDeclarationList list) {
    for (final variable in list.variables) {
      _check(
        variable.name,
        variable.declaredFragment?.element.type,
      );
    }
  }
}

/// Whether [type] is a general type of Dart, or a future of one.
bool isGeneral(DartType type) {
  if (type is DynamicType) return true;
  if (type is! InterfaceType) return false;
  if (type.isDartAsyncFuture || type.isDartAsyncFutureOr) {
    return type.typeArguments.every(isGeneral);
  }
  final element = type.element;
  return element.library.uri.isScheme('dart') && _general.contains(element.name);
}

/// The overridden declaration chooses the types of [node].
bool _isOverride(AnnotatedNode node) {
  return node.metadata.any((annotation) => annotation.name.name == 'override');
}
