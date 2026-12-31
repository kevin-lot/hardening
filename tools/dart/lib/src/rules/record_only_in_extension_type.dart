/// Checks the rule prompts-export/apply-guidelines-generated/rules/no-tuple.md of Hardening.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';

/// A record type is written only as the representation of an extension type.
// hardening-rule: no-tuple
class RecordOnlyInExtensionType extends AnalysisRule {
  RecordOnlyInExtensionType()
    : super(
        description: 'A record type is written only in an extension type.',
        name: 'record_only_in_extension_type',
      );

  static const code = LintCode(
    'record_only_in_extension_type',
    'A record type is written only as the representation of an extension type.',
    correctionMessage: 'Try an extension type around the record.',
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
    registry.addRecordTypeAnnotation(this, _Visitor(this, context));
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
  void visitRecordTypeAnnotation(RecordTypeAnnotation node) {
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(
      content: unit.content,
      path: unit.file.path,
    )) {
      return;
    }
    if (isRepresentation(node)) return;
    rule.reportAtNode(node);
  }
}

/// Whether [type] is the representation of an `extension type`. A record
/// inside the representation is not.
bool isRepresentation(RecordTypeAnnotation type) {
  final parameter = type.parent;
  if (parameter is! FormalParameter) return false;
  final constructor = parameter.parent?.parent;
  return constructor is PrimaryConstructorDeclaration && constructor.parent is ExtensionTypeDeclaration;
}
