// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/rules/sorted_cases.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

@reflectiveTest
class SortedCasesTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = SortedCases();
    super.setUp();
  }

  void test_alternatives() async {
    await assertDiagnostics(
      r'''
int f(int x) => switch (x) {
  3 || 4 => 1,
  1 || 9 => 2,
  _ => 3,
};
''',
      [lint(46, 1)],
    );
  }

  void test_dot_shorthand() async {
    await assertDiagnostics(
      r'''
enum E { a, b }
int f(E x) => switch (x) {
  .b => 1,
  .a => 2,
};
''',
      [lint(56, 2)],
    );
  }

  void test_empty_cases_take_the_code_of_the_next() async {
    await assertNoDiagnostics(r'''
void f(int x) {
  switch (x) {
    case 1:
    case 5:
      print(1);
    case 3:
      print(3);
    case 9:
    default:
      print(0);
  }
}
''');
  }

  void test_enum() async {
    await assertDiagnostics(
      r'''
enum E { a, b }
int f(E x) {
  switch (x) {
    case E.b:
      return 1;
    case E.a:
      return 2;
  }
}
''',
      [lint(83, 3)],
    );
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
int f(int x) => switch (x) { 2 => 1, 1 => 2, _ => 3 };
''');
  }

  void test_guard() async {
    await assertNoDiagnostics(r'''
int f(int x, bool y) => switch (x) { 2 when y => 1, 1 => 2, _ => 3 };
''');
  }

  void test_label() async {
    await assertNoDiagnostics(r'''
void f(int x) {
  switch (x) {
    case 2:
      continue one;
    one:
    case 1:
      print(1);
  }
}
''');
  }

  void test_numbers_by_value() async {
    await assertNoDiagnostics(r'''
int f(int x) => switch (x) { -1 => 1, 2 => 2, 10 => 3, _ => 4 };
''');
  }

  void test_patterns_that_can_overlap() async {
    await assertNoDiagnostics(r'''
int f(Object x) => switch (x) { String() => 1, 3 => 2, 1 => 3, _ => 4 };
''');
  }

  void test_texts() async {
    await assertDiagnostics(
      r'''
int f(String x) => switch (x) { 'b' => 1, 'a' => 2, _ => 3 };
''',
      [lint(42, 3)],
    );
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(SortedCasesTest);
  });
}
