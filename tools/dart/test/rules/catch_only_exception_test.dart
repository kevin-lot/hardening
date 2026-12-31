// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/rules/catch_only_exception.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

/// The false SDK of the tests has no `onError`.
const _onError = '''
class NotFound implements Exception {}

extension on Future<int> {
  void onError<E extends Object>() {}
}

''';

@reflectiveTest
class CatchOnlyExceptionTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = CatchOnlyException();
    super.setUp();
  }

  void test_catch_error() async {
    await _reports(
      code: 'void f(Future<int> a) => a.catchError((_) => 1);',
      reported: 'catchError',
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
    await _catches(clause: 'on Error', reported: 'Error');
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
    await _catches(
      clause: 'on Exception catch (_)',
      reported: 'Exception',
    );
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

  void test_handle_error() async {
    // The false SDK of the tests has no `handleError`.
    await _reports(
      code:
          "import 'dart:async';\n\n"
          'extension on Stream<int> {\n  void handleError(Function f) {}\n}\n\n'
          'void f(Stream<int> a) => a.handleError((_) {});',
      reported: 'handleError',
    );
  }

  void test_object() async {
    await _catches(clause: 'on Object', reported: 'Object');
  }

  void test_on_error() async {
    await _reports(
      code: '${_onError}void f(Future<int> a) => a.onError<Object>();',
      reported: 'onError',
    );
  }

  void test_on_error_with_an_exact_type() async {
    await assertNoDiagnostics('${_onError}void f(Future<int> a) => a.onError<NotFound>();\n');
  }

  void test_then() async {
    await _reports(
      code: 'void f(Future<int> a) => a.then((x) => x, onError: (_) => 1);',
      reported: 'then',
    );
  }

  void test_then_without_on_error() async {
    await assertNoDiagnostics('void f(Future<int> a) => a.then((x) => x);\n');
  }

  void test_type_of_error() async {
    await _catches(
      clause: 'on ArgumentError',
      reported: 'ArgumentError',
    );
  }

  void test_without_a_type() async {
    await _catches(clause: 'catch (_)', reported: 'catch');
  }

  Future<void> _catches({
    required String clause,
    required String reported,
  }) async {
    await _reports(
      code: 'void f() {\n  try {\n    print(1);\n  } $clause {}\n}',
      reported: reported,
    );
  }

  /// The only finding in [code] is on the last [reported].
  Future<void> _reports({
    required String code,
    required String reported,
  }) async {
    await assertDiagnostics(
      '$code\n',
      [
        lint(
          code.lastIndexOf(reported),
          reported.length,
        ),
      ],
    );
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(CatchOnlyExceptionTest);
  });
}
