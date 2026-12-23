// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/rules/catch_only_exception.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

@reflectiveTest
class CatchOnlyExceptionTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = CatchOnlyException();
    super.setUp();
  }

  void test_catch_error() async {
    await _reports(
      'void f(Future<int> a) => a.catchError((_) => 1);',
      'catchError',
    );
  }

  void test_catch_error_of_a_class() async {
    await assertNoDiagnostics(r'''
class C {
  void catchError() {}
}

void f(C c) => c.catchError();
''');
  }

  void test_catch_error_with_a_test() async {
    await assertNoDiagnostics(r'''
class NotFound implements Exception {}

void f(Future<int> a) =>
    a.catchError((_) => 1, test: (error) => error is NotFound);
''');
  }

  void test_error() async {
    await _catches('on Error', 'Error');
  }

  void test_exact_exception() async {
    await assertNoDiagnostics(r'''
class NotFound implements Exception {}

void f() {
  try {
    print(1);
  } on NotFound catch (error) {
    print(error);
  }
}
''');
  }

  void test_exception() async {
    await _catches('on Exception catch (_)', 'Exception');
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
void f() {
  try {
    print(1);
  } catch (_) {}
}
''');
  }

  void test_object() async {
    await _catches('on Object', 'Object');
  }

  void test_type_of_error() async {
    await _catches('on ArgumentError', 'ArgumentError');
  }

  void test_without_a_type() async {
    await _catches('catch (_)', 'catch');
  }

  Future<void> _catches(String clause, String reported) async {
    await _reports(
      'void f() {\n  try {\n    print(1);\n  } $clause {}\n}',
      reported,
    );
  }

  /// The only finding in [code] is on the last [reported].
  Future<void> _reports(String code, String reported) async {
    await assertDiagnostics('$code\n', [
      lint(code.lastIndexOf(reported), reported.length),
    ]);
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(CatchOnlyExceptionTest);
  });
}
