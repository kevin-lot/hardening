/// Checks the rule prompts-export/apply-guidelines-generated/rules/named-parameters.md of Hardening.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';

/// The number of positional parameters that a reader cannot remember.
const _tooMany = 4;

/// Two positional parameters of one type, or 4 positional parameters, have
/// names: a call with a wrong order compiles.
// hardening-rule: named-parameters
class NamedParameters extends AnalysisRule {
  NamedParameters()
    : super(
        description: 'The parameters that a call can swap have names.',
        name: 'named_parameters',
      );

  static const code = LintCode(
    'named_parameters',
    "The positional parameter '{0}' is easy to swap in a call.",
    correctionMessage: 'Try named parameters for this declaration.',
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
    registry.addFormalParameterList(this, _Visitor(this, context));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final RuleContext context;
  final AnalysisRule rule;

  @override
  void visitFormalParameterList(FormalParameterList node) {
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(content: unit.content, path: unit.file.path)) return;
    if (!_choosesItsParameters(node)) return;
    final positional = [
      for (final parameter in node.parameters)
        if (parameter.isPositional && !_hasFixedPlace(parameter)) parameter,
    ];
    if (_isSymmetric(positional)) return;
    final name = _swappable(positional)?.name;
    if (name == null) return;
    rule.reportAtToken(name, arguments: [name.lexeme]);
  }
}

/// Whether the declaration of [list] can give names to its parameters. A
/// closure, an override, an operator and native code have a fixed signature.
bool _choosesItsParameters(FormalParameterList list) {
  return switch (list.parent) {
    ConstructorDeclaration(:final externalKeyword) => externalKeyword == null,
    FunctionExpression(parent: FunctionDeclaration(:final externalKeyword)) =>
      externalKeyword == null,
    MethodDeclaration(
      :final externalKeyword,
      :final isOperator,
      :final metadata,
    ) =>
      externalKeyword == null &&
          !isOperator &&
          !metadata.any((annotation) => annotation.name.name == 'override'),
    PrimaryConstructorDeclaration() => true,
    _ => false,
  };
}

/// Whether something else gives the place of [parameter]: the parent class for
/// `super.`, a caller for `_`, which cannot be a name.
bool _hasFixedPlace(FormalParameter parameter) {
  return parameter is SuperFormalParameter || parameter.name?.lexeme == '_';
}

/// Whether [positional] is `(a, b)`: the two values have the same role, as in
/// the comparator of a sort.
bool _isSymmetric(List<FormalParameter> positional) {
  return positional.length == 2 &&
      positional.first.name?.lexeme == 'a' &&
      positional.last.name?.lexeme == 'b';
}

/// The first of [positional] that a call can swap with one before it, or that
/// is one too many. Null when the types find each error.
FormalParameter? _swappable(List<FormalParameter> positional) {
  final seen = <DartType>{};
  for (final parameter in positional) {
    final type = parameter.declaredFragment?.element.type;
    if (type != null && !seen.add(type)) return parameter;
  }
  return positional.elementAtOrNull(_tooMany - 1);
}
