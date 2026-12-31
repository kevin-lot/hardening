/// Checks the rule prompts-export/apply-guidelines-generated/rules/no-tuple.md of Hardening for
/// the positional getters.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';

/// The name of a positional getter of a record: `$1`, `$2`.
final _positional = RegExp(r'^\$[1-9][0-9]*$');

/// No positional getter of a record: its name does not tell the value.
// hardening-rule: no-tuple
class NoPositionalRecordGetter extends AnalysisRule {
  NoPositionalRecordGetter()
    : super(
        description: 'No positional getter of a record.',
        name: 'no_positional_record_getter',
      );

  static const code = LintCode(
    'no_positional_record_getter',
    "The getter '{0}' does not tell what the value is.",
    correctionMessage: 'Try a named field, or a pattern.',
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
      ..addPrefixedIdentifier(this, visitor)
      ..addPropertyAccess(this, visitor);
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
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    _check(node.prefix.staticType, node.identifier);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    _check(
      node.realTarget.staticType,
      node.propertyName,
    );
  }

  void _check(
    DartType? target,
    SimpleIdentifier getter,
  ) {
    if (!_positional.hasMatch(getter.name)) return;
    // A class can have a getter with this name too.
    final type = target is TypeParameterType ? target.bound : target;
    if (type is! RecordType) return;
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(
      content: unit.content,
      path: unit.file.path,
    )) {
      return;
    }
    rule.reportAtNode(getter, arguments: [getter.name]);
  }
}
