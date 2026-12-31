// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/edit.dart';
import 'package:hardening/src/fixes/sort_arguments.dart';
import 'package:hardening/src/rules/sorted_arguments.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

@reflectiveTest
class SortedArgumentsTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = SortedArguments();
    super.setUp();
  }

  void test_child_and_children_last() async {
    await assertNoDiagnostics(r'''
void f({int? a, int? child, int? children, int? z}) {}
void g() => f(a: 1, z: 2, child: 3, children: 4);
''');
  }

  void test_child_not_last() async {
    await assertDiagnostics(
      r'''
void f({int? child, int? z}) {}
void g() => f(child: 1, z: 2);
''',
      [lint(46, 5)],
    );
  }

  void test_file_named_g_dart() async {
    final path = '$testPackageLibPath/a.g.dart';
    newFile(
      path,
      'void f({int? a, int? b}) {}\nvoid g() => f(b: 2, a: 1);\n',
    );
    await assertNoDiagnosticsInFile(path);
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
void f({int? a, int? b}) {}
void g() => f(b: 1, a: 2);
''');
  }

  void test_not_sorted() async {
    await assertDiagnostics(
      r'''
void f({int? a, int? b}) {}
void g() => f(b: 1, a: 2);
''',
      [lint(42, 1)],
    );
  }

  void test_not_sorted_with_values_that_run_code() async {
    await assertDiagnostics(
      r'''
void f({int? a, int? b}) {}
int h() => 1;
void g() => f(b: h(), a: h());
''',
      [lint(56, 1)],
    );
  }

  void test_positional_arguments_do_not_count() async {
    await assertNoDiagnostics(r'''
void f(int z, int y, {int? a, int? b}) {}
void g() => f(2, 1, a: 1, b: 2);
''');
  }

  void test_sorted() async {
    await assertNoDiagnostics(r'''
void f({int? a, int? b, int? c}) {}
void g() => f(a: 1, b: 2, c: 3);
''');
  }

  void test_sorted_with_values_that_run_code() async {
    await assertNoDiagnostics(r'''
void f({int? a, int? b}) {}
int h() => 1;
void g() => f(a: h(), b: h());
''');
  }
}

class _Lists extends RecursiveAstVisitor<void> {
  ArgumentList? first;

  @override
  void visitArgumentList(ArgumentList node) {
    first ??= node;
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(SortedArgumentsTest);
  });

  group(
    'the fix',
    () {
      test(
        'sorts the named arguments, positional ones stay',
        () {
          expect(
            _fixed('void g() => f(1, c: 3, a: 1, child: 0, b: 2);'),
            'void g() => f(1, a: 1, b: 2, c: 3, child: 0);',
          );
        },
      );

      test(
        'keeps a list where a value runs code as it is',
        () {
          expect(
            _fixed('void g() => f(b: h(), a: 1);'),
            isNull,
          );
        },
      );

      test(
        'keeps a list with a comment as it is',
        () {
          expect(
            _fixed('void g() => f(b: 2, // two\n a: 1);'),
            isNull,
          );
        },
      );
    },
  );
}

/// [source] after the fix on its first argument list.
String? _fixed(String source) {
  final unit = parseString(content: source).unit;
  final list = (_Lists()..visitCompilationUnit(unit)).first ?? fail('No arguments.');
  final edits = sortEdits(list, source);
  if (edits == null) return null;
  var text = source;
  // From the end: the offsets before stay right.
  for (final Edit(:range, text: replacement) in edits.reversed) {
    text = text.replaceRange(range.offset, range.end, replacement);
  }
  return text;
}
