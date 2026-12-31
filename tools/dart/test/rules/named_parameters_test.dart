// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/rules/named_parameters.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

@reflectiveTest
class NamedParametersTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = NamedParameters();
    super.setUp();
  }

  void test_closure() async {
    await assertNoDiagnostics(r'''
final f = (int from, int to) => from + to;
''');
  }

  void test_constructor() async {
    await _assertFinding('class A { A(int from, int to); }');
  }

  void test_different_types() async {
    await assertNoDiagnostics(r'''
void f(int count, String name, bool sure) {}
''');
  }

  void test_external() async {
    await assertNoDiagnostics(r'''
external int f(int from, int to);
class A {
  external A(int from, int to);
  external int f(int from, int to);
}
''');
  }

  void test_field_parameters() async {
    await _assertFinding(
      'class A { A(this.from, this.to); final int from; final int to; }',
      at: 'to)',
    );
  }

  void test_four_parameters() async {
    await _assertFinding('void f(int count, String name, bool sure, double to) {}');
  }

  void test_function_type() async {
    await assertNoDiagnostics(r'''
typedef F = void Function(int from, int to);
void f(void Function(int from, int to) g) {}
void h(void g(int from, int to)) {}
''');
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
void f(int from, int to) {}
''');
  }

  void test_generic_types() async {
    await assertNoDiagnostics(r'''
void f(List<int> counts, List<String> names) {}
''');
  }

  void test_local_function() async {
    await _assertFinding('void f() { void g(int from, int to) {} g(1, 2); }');
  }

  void test_method() async {
    await _assertFinding('class A { void f(int from, int to) {} }');
  }

  void test_named() async {
    await assertNoDiagnostics(r'''
void f({required int from, required int to}) {}
void g(int from, {required int to}) {}
void h(int count, String name, {bool a = true, bool b = true}) {}
''');
  }

  void test_operator() async {
    await assertNoDiagnostics(r'''
class A {
  void operator []=(int index, int value) {}
}
''');
  }

  void test_optional_positional() async {
    await _assertFinding('void f(int from, [int to = 0]) {}');
  }

  void test_override() async {
    await assertNoDiagnostics(r'''
abstract class A {
  void f({required int from, required int to});
}
class B implements Comparator2 {
  @override
  void f(int from, int to) {}
}
abstract class Comparator2 {
  // ignore: named_parameters
  void f(int from, int to);
}
''');
  }

  void test_primary_constructor() async {
    await _assertFinding('class A(final int from, final int to);');
  }

  void test_same_type() async {
    await _assertFinding('void f(int from, String name, int to) {}');
  }

  void test_super_parameters() async {
    await assertNoDiagnostics(r'''
class A {
  // ignore: named_parameters
  A(int from, int to);
}
class B extends A {
  B(super.from, super.to);
}
''');
  }

  void test_symmetric() async {
    await assertNoDiagnostics(r'''
int f(int a, int b) => a.compareTo(b);
''');
  }

  void test_three_parameters_with_a_and_b() async {
    await _assertFinding(
      'void f(int a, int b, int c) {}',
      at: 'b,',
    );
  }

  void test_wildcards() async {
    await assertNoDiagnostics(r'''
void f(int _, int _) {}
''');
  }

  /// One finding in [code], for the parameter at the first [at].
  Future<void> _assertFinding(
    String code, {
    String at = 'to',
  }) {
    return assertDiagnostics(
      code,
      [
        lint(
          code.indexOf(at),
          at.replaceAll(RegExp('[^a-z]'), '').length,
        ),
      ],
    );
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(NamedParametersTest);
  });
}
