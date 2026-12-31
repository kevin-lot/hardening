// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/rules/throw_only_error.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

@reflectiveTest
class ThrowOnlyErrorTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = ThrowOnlyError();
    super.setUp();
  }

  void test_add_error() async {
    await _reports(
      // The false SDK of the tests has no `addError`.
      code:
          "import 'dart:async';\n\n"
          'extension on StreamSink<int> {\n  void addError(Object e) {}\n}\n\n'
          "void f(StreamSink<int> c) => c.addError(Exception('a'));",
      reported: "Exception('a')",
    );
  }

  void test_complete_error() async {
    await _reports(
      code:
          "import 'dart:async';\n\n"
          "void f(Completer<int> c) => c.completeError(Exception('a'));",
      reported: "Exception('a')",
    );
  }

  void test_complete_error_of_a_class() async {
    await assertNoDiagnostics(r'''
class C {
  void completeError(String text) {}
}

void f(C c) => c.completeError('a');
''');
  }

  void test_error() async {
    await assertNoDiagnostics(r'''
class MyError extends Error {}

void f(ArgumentError error) => throw error;

void g() => throw ArgumentError('a');

void h() => throw MyError();

void i<T extends Error>(T error) => throw error;

Future<int> j() => Future.error(ArgumentError('a'));
''');
  }

  void test_exception() async {
    await _reports(
      code: "void f() => throw Exception('a');",
      reported: "Exception('a')",
    );
  }

  void test_future_error() async {
    await _reports(
      code: "Future<int> f() => Future.error(Exception('a'));",
      reported: "Exception('a')",
    );
  }

  void test_generated_file() async {
    await assertNoDiagnostics("// GENERATED CODE - DO NOT MODIFY BY HAND\nvoid f() => throw 'a';\n");
  }

  void test_in_a_test() async {
    final path = '$testPackageRootPath/test/a_test.dart';
    newFile(path, "void f() => throw 'a';\n");
    await assertNoDiagnosticsInFile(path);
  }

  void test_in_an_expression() async {
    await _reports(
      code: 'int f(int? a) => a ?? (throw 1);',
      reported: '1',
    );
  }

  void test_object() async {
    await _reports(
      code: 'void f(Object a) => throw a;',
      reported: 'a',
    );
  }

  void test_rethrow() async {
    await assertNoDiagnostics(r'''
void f() {
  try {
    print(1);
  } on ArgumentError {
    rethrow;
  }
}
''');
  }

  void test_throw_with_stack_trace() async {
    // The false SDK of the tests has no `Error.throwWithStackTrace`.
    await _reports(
      code:
          'class E {\n  static void throwWithStackTrace(Object e, StackTrace s) {}\n}\n\n'
          'void f(Exception e, StackTrace s) => E.throwWithStackTrace(e, s);',
      length: 1,
      reported: 'e, s',
    );
  }

  /// The only finding in [code] is on the last [reported].
  Future<void> _reports({
    required String code,
    required String reported,
    int? length,
  }) async {
    await assertDiagnostics(
      '$code\n',
      [
        lint(
          code.lastIndexOf(reported),
          length ?? reported.length,
        ),
      ],
    );
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ThrowOnlyErrorTest);
  });
}
