/// Checks the rule prompts-export/apply-guidelines-generated/rules/aliases.md of Hardening.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';

/// A `typedef` names only a function type: for the compiler, the alias of
/// another type is that type.
// hardening-rule: aliases
class TypedefOnlyForFunction extends AnalysisRule {
  TypedefOnlyForFunction()
    : super(
        description: 'A typedef names only a function type.',
        name: 'typedef_only_for_function',
      );

  static const code = LintCode(
    'typedef_only_for_function',
    "The typedef '{0}' does not name a function type.",
    correctionMessage: 'Try an extension type, or the type itself.',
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
    registry.addGenericTypeAlias(this, _Visitor(this, context));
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
  void visitGenericTypeAlias(GenericTypeAlias node) {
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(
      content: unit.content,
      path: unit.file.path,
    )) {
      return;
    }
    if (node.type is GenericFunctionType) return;
    rule.reportAtToken(node.name, arguments: [node.name.lexeme]);
  }
}
