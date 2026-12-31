/// Checks the rule prompts-export/apply-guidelines-generated/rules/order-dart.md of Hardening for
/// named parameters.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';
import '../keys.dart';

/// The named parameters of a declaration: `super.key`, the `required` ones,
/// then the optional ones, each group by name.
// hardening-rule: order-dart
class SortedParameters extends AnalysisRule {
  SortedParameters()
    : super(
        description:
            'Named parameters: super.key, the required ones, then the '
            'optional ones, each group by name.',
        name: 'sorted_parameters',
      );

  static const code = LintCode(
    'sorted_parameters',
    "The named parameter '{0}' is not in order: super.key, required, "
        'optional, each by name.',
    correctionMessage: 'Try sorting the named parameters.',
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
  _Visitor(
    this.rule,
    this.context,
  );

  final RuleContext context;
  final AnalysisRule rule;

  @override
  void visitFormalParameterList(FormalParameterList node) {
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(
      content: unit.content,
      path: unit.file.path,
    )) {
      return;
    }
    final named = namedParameters(node);
    final sorted = sortedParameters(node);
    for (var i = 0; i < named.length; i++) {
      if (named[i] == sorted[i]) continue;
      final name = named[i].name;
      if (name == null) return;
      rule.reportAtToken(name, arguments: [name.lexeme]);
      return;
    }
  }
}

/// The named parameters of [list], in their order in the source.
List<FormalParameter> namedParameters(FormalParameterList list) {
  return [
    for (final parameter in list.parameters)
      if (parameter.isNamed) parameter,
  ];
}

/// The named parameters of [list], in the order of the rule.
List<FormalParameter> sortedParameters(FormalParameterList list) {
  return stableSort(namedParameters(list), _key);
}

List<Object> _key(FormalParameter parameter) {
  final name = parameter.name?.lexeme ?? '';
  if (parameter is SuperFormalParameter && name == 'key') return [0];
  return [if (parameter.isRequiredNamed) 1 else 2, ...nameKey(name)];
}
