/// Checks the rule prompts-export/apply-guidelines-generated/rules/one-import.md of Hardening for
/// the lists of names.
library;

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import '../generated.dart';

/// One name for each `show`: a new name adds one line to the diff.
// hardening-rule: one-import
class OneImport extends AnalysisRule {
  OneImport()
    : super(
        description: 'One name for each show of an import or an export.',
        name: 'one_import',
      );

  static const code = LintCode(
    'one_import',
    'This directive shows a list of names.',
    correctionMessage: 'Try writing one directive for each name.',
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
    registry.addShowCombinator(this, _Visitor(this, context));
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
  void visitShowCombinator(ShowCombinator node) {
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(
      content: unit.content,
      path: unit.file.path,
    )) {
      return;
    }
    if (node.shownNames.length < 2) return;
    final directive = node.parent;
    if (directive is! NamespaceDirective) return;
    // Two deferred imports cannot have the same prefix.
    if (directive is ImportDirective && directive.deferredKeyword != null) {
      return;
    }
    rule.reportAtToken(directive.firstTokenAfterCommentAndMetadata);
  }
}
