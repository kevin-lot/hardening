// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/rules/no_effect_in_value.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

@reflectiveTest
class NoEffectInValueTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = NoEffectInValue();
    super.setUp();
  }

  void test_assignment_in_argument() async {
    await _assertFinding(
      code: 'void f(int a) { g(a = 1); }',
      text: '=',
    );
  }

  void test_assignment_in_condition() async {
    await _assertFinding(
      code: 'void f(bool a) { if (a = true) {} }',
      text: '= t',
    );
  }

  void test_assignment_in_ternary() async {
    await _assertFinding(
      code: 'int f(bool a, bool b) => (a |= b) ? 1 : 0;',
      text: '|=',
    );
  }

  void test_body_of_closure() async {
    await assertNoDiagnostics(r'''
void f(int a, List<int> b) {
  b.forEach((c) => a = c);
  b.forEach((c) => a++);
  b.forEach((c) {
    a += c;
  });
}
''');
  }

  void test_cascade_in_argument() async {
    await assertNoDiagnostics(r'''
class A {
  int b = 0;
}
void f() => print(A()..b = 1);
''');
  }

  void test_chain() async {
    await assertNoDiagnostics(r'''
int f(int a, int b) {
  final c = a = 1;
  a = b = c;
  return a = b;
}
''');
  }

  void test_chain_after_a_pattern() async {
    await assertNoDiagnostics(r'''
int f((int, int) a, (int, int) b) {
  final (c, d) = a = b;
  return c + d;
}
''');
  }

  void test_chain_in_a_constructor() async {
    await assertNoDiagnostics(r'''
class A {
  A() : b = _last = 1;
  static int _last = 0;
  final int b;
  int get last => _last;
}
''');
  }

  void test_chain_in_a_generator() async {
    await assertNoDiagnostics(r'''
Iterable<int> f(int a) sync* {
  yield a = 1;
}
''');
  }

  void test_chain_in_argument() async {
    await _assertFinding(
      code: 'void f(int? a) { g(a ??= 1); }',
      text: '??=',
    );
  }

  void test_compound_as_value() async {
    await _assertFinding(
      code: 'void f(int a) { final b = a += 1; g(b); }',
      text: '+=',
    );
  }

  void test_compound_in_chain() async {
    await _assertFinding(
      code: 'void f(int a, int b) { b += a = 1; }',
      text: '= 1',
    );
  }

  void test_decrement_in_argument() async {
    await _assertFinding(
      code: 'void f(int a) { g(--a); }',
      text: '--',
    );
  }

  void test_default_value() async {
    await assertNoDiagnostics(r'''
void f(Map<int, List<int>> a) {
  (a[0] ??= []).add(1);
}
''');
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
void f(int a) => print(a++);
''');
  }

  void test_increment_as_index() async {
    await _assertFinding(
      code: 'int f(List<int> a, int b) { return a[b++]; }',
      text: '++',
    );
  }

  void test_increment_as_value() async {
    await _assertFinding(
      code: 'void f(int a) { final b = ++a; g(b); }',
      text: '++',
    );
  }

  void test_increment_in_calculation_of_closure() async {
    await _assertFinding(
      code: 'void f(int a, List<int> b) { b.map((c) => c + a++); }',
      text: '++',
    );
  }

  void test_increment_in_named_argument() async {
    await _assertFinding(
      code: 'void f(int a) { h(b: a++); }',
      text: '++',
    );
  }

  void test_increment_in_positional_argument() async {
    await _assertFinding(
      code: 'void f(int a) { g(a++); }',
      text: '++',
    );
  }

  void test_increment_in_string() async {
    await _assertFinding(
      code: r"void f(int a) { g('${a++}'); }",
      text: '++',
    );
  }

  void test_increment_of_field_initializer() async {
    await _assertFinding(
      code: 'class A { A() : b = _c++; static int _c = 0; final int b; }',
      text: '++',
    );
  }

  void test_loop() async {
    await assertNoDiagnostics(r'''
void f(int a) {
  for (a = 0; a < 3; a++) {}
  for (var i = 0; i < 3; i += 2) {}
}
''');
  }

  void test_loop_in_condition() async {
    await _assertFinding(
      code: 'void f(int a) { for (; a++ < 3;) {} }',
      text: '++',
    );
  }

  void test_loop_of_collection_in_argument() async {
    await assertNoDiagnostics(r'''
void f() => print([for (var i = 0; i < 3; i++) i]);
''');
  }

  void test_negation() async {
    await assertNoDiagnostics(r'''
void f(bool a, int b) => print([!a, -b]);
''');
  }

  void test_parentheses() async {
    await _assertFinding(
      code: 'void f(int a) { g((a = 1)); }',
      text: '=',
    );
  }

  void test_pattern_in_argument() async {
    await _assertFinding(
      code: 'void f(int a, int b) { g((a, b) = (1, 2)); }',
      text: '=',
    );
  }

  void test_statement() async {
    await assertNoDiagnostics(r'''
void f(int a, int b) {
  a++;
  --a;
  a = 1;
  a += 2;
  (a, b) = (b, a);
}
''');
  }

  /// One finding in [code], at the first [text], for the operator there.
  Future<void> _assertFinding({
    required String code,
    required String text,
  }) {
    return assertDiagnostics(
      '$code\nvoid g(Object? a) {}\nvoid h({int? b}) {}\n',
      [
        lint(
          code.indexOf(text),
          text.split(' ').first.length,
        ),
      ],
    );
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(NoEffectInValueTest);
  });
}
