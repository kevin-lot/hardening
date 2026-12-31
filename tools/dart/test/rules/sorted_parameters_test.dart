// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/edit.dart';
import 'package:hardening/src/fixes/sort_parameters.dart';
import 'package:hardening/src/rules/sorted_parameters.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

@reflectiveTest
class SortedParametersTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = SortedParameters();
    super.setUp();
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
void f({int? b, int? a}) {}
''');
  }

  void test_in_order() async {
    await assertNoDiagnostics(r'''
class A {
  const A({this.key});
  final Object? key;
}
class B extends A {
  const B({super.key, required this.b, this.a, this.C});
  final int b;
  final int? a;
  final int? C;
}
void f(int z, int y, {required int b, int? a, int? c}) {}
''');
  }

  void test_optional_before_required() async {
    await assertDiagnostics(
      r'''
void f({int? a, required int b}) {}
''',
      [lint(13, 1)],
    );
  }

  void test_positional_parameters_keep_their_order() async {
    await assertNoDiagnostics(r'''
void f(int b, int a, [int? d, int? c]) {}
''');
  }

  void test_super_key_first() async {
    await assertDiagnostics(
      r'''
class A {
  const A({this.key});
  final Object? key;
}
class B extends A {
  const B({required this.b, super.key});
  final int b;
}
''',
      [lint(101, 1)],
    );
  }
}

/// The lists of parameters of a file.
class _Lists extends RecursiveAstVisitor<void> {
  final found = <FormalParameterList>[];

  @override
  void visitFormalParameterList(FormalParameterList node) {
    found.add(node);
    super.visitFormalParameterList(node);
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(SortedParametersTest);
  });

  group(
    'the fix',
    () {
      test(
        'puts super.key, then the required ones, then the others',
        () {
          expect(
            _fixed('void f(int a, {int? c, required int d, required int b}) {}'),
            'void f(int a, {required int b, required int d, int? c}) {}',
          );
        },
      );

      test(
        'keeps a list with a comment as it is',
        () {
          expect(
            _fixed('void f({int? b, // why\n int? a}) {}'),
            isNull,
          );
        },
      );
    },
  );
}

/// [source] after the fix on its first list of parameters.
String? _fixed(String source) {
  final unit = parseString(content: source).unit;
  final lists = _Lists();
  unit.accept(lists);
  final edits = sortParametersEdits(lists.found.first, source);
  if (edits == null) return null;
  var text = source;
  // From the end: the offsets before stay right.
  for (final Edit(:range, text: replacement) in edits.reversed) {
    text = text.replaceRange(range.offset, range.end, replacement);
  }
  return text;
}
