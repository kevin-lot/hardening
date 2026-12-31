/// Checks the rule prompts-export/apply-guidelines-generated/rules/short-comments.md of Hardening.
library;

import 'dart:math';

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';
import 'package:analyzer/source/line_info.dart';

import '../generated.dart';

/// The most lines a comment can have.
const maxCommentLines = 2;

/// The most characters of a line of a comment: the width of rule line-width.
const maxCommentWidth = 120;

/// Directives for the tools, not text for the reader: they do not count.
final _directive = RegExp(r'^//\s*(coverage:|dart format|hardening-rule:|ignore:|ignore_for_file:)');

/// A comment has 1 or 2 lines of the width. Code blocks do not count.
// hardening-rule: short-comments
class ShortComments extends MultiAnalysisRule {
  ShortComments()
    : super(
        description: 'A comment has $maxCommentLines lines at most.',
        name: 'short_comments',
      );

  static const linesCode = LintCode(
    'short_comments',
    'This comment has {0} lines; the most is $maxCommentLines.',
    correctionMessage: 'Try a shorter comment that tells why.',
  );

  static const widthCode = LintCode(
    'short_comments',
    'This comment has a line of {0} characters; the most is $maxCommentWidth.',
    correctionMessage: 'Try to cut it between two words.',
  );

  @override
  List<DiagnosticCode> get diagnosticCodes {
    return [linesCode, widthCode];
  }

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    registry.addCompilationUnit(this, _Visitor(this, context));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(
    this.rule,
    this.context,
  );

  final RuleContext context;
  final ShortComments rule;

  @override
  void visitCompilationUnit(CompilationUnit node) {
    final unit = context.currentUnit;
    if (unit == null) return;
    if (isGenerated(
      content: unit.content,
      path: unit.file.path,
    )) {
      return;
    }
    for (final block in commentBlocks(node.beginToken, node.lineInfo)) {
      final lines = countedLines(block);
      final longest = longestLine(block, unit.content);
      final isLong = lines > maxCommentLines;
      if (!isLong && longest <= maxCommentWidth) continue;
      final first = block.first;
      rule.reportAtOffset(
        first.offset,
        block.last.end - first.offset,
        arguments: [if (isLong) lines else longest],
        diagnosticCode: isLong ? ShortComments.linesCode : ShortComments.widthCode,
      );
    }
  }
}

/// The comments of the file, in blocks: `//` lines that follow each other,
/// of the same kind (doc or not). A `/* */` comment is a block of its own.
List<List<Token>> commentBlocks(
  Token first,
  LineInfo lineInfo,
) {
  final blocks = <List<Token>>[];
  int line(int offset) {
    return lineInfo.getLocation(offset).lineNumber;
  }

  Token? token = first;
  while (token != null) {
    Token? comment = token.precedingComments;
    while (comment != null) {
      final previous = blocks.isEmpty ? null : blocks.last.last;
      final joins =
          previous != null &&
          _isLine(previous) &&
          _isLine(comment) &&
          _isDoc(previous) == _isDoc(comment) &&
          line(comment.offset) == line(previous.offset) + 1;
      if (joins) {
        blocks.last.add(comment);
        comment = comment.next;
        continue;
      }
      blocks.add([comment]);
      comment = comment.next;
    }
    if (token.isEof) break;
    token = token.next;
  }
  return blocks;
}

/// The full lines of [block], with the spaces before it. Empty when they have code too.
List<String> commentLines(
  List<Token> block,
  String content,
) {
  final offset = block.first.offset;
  final start = offset == 0 ? 0 : content.lastIndexOf('\n', offset - 1) + 1;
  final after = content.substring(block.last.end).split('\n').first;
  if (content.substring(start, offset).trim().isNotEmpty || after.trim().isNotEmpty) return const [];
  return content.substring(start, block.last.end).split('\n');
}

/// The number of lines of [block] that a reader reads.
int countedLines(List<Token> block) {
  return _textLines([for (final comment in block) ...comment.lexeme.split('\n')]).length;
}

/// Whether [line] is for a tool, not for the reader.
bool isDirective(String line) {
  return _directive.hasMatch(line.trim());
}

/// The length of the longest line that a reader reads in [block]. 0 when a word is too long for one line, as a link,
/// or when the lines have code too.
int longestLine(
  List<Token> block,
  String content,
) {
  final lines = _textLines(commentLines(block, content));
  var longest = 0;
  for (final line in lines) {
    final start = line.length - line.trimLeft().length + '/// '.length;
    if (line.split(' ').any((word) => start + word.length > maxCommentWidth)) return 0;
    longest = max(longest, line.length);
  }
  return longest;
}

bool _isDoc(Token comment) {
  return comment.lexeme.startsWith('///');
}

bool _isLine(Token comment) {
  return comment.lexeme.startsWith('//');
}

/// The lines of a comment without the directives, the code blocks, and the ends of a `/* */` alone on their line.
List<String> _textLines(List<String> lines) {
  final texts = <String>[];
  var inCode = false;
  for (final full in lines) {
    final line = full.trim();
    final body = line.replaceFirst(RegExp(r'^(///?|/\*+|\*/?)\s?'), '');
    if (body.startsWith('```')) {
      inCode = !inCode;
      continue;
    }
    if (inCode || isDirective(line)) continue;
    if (body.isEmpty && (line.startsWith('/*') || line.endsWith('*/'))) continue;
    texts.add(full);
  }
  return texts;
}
