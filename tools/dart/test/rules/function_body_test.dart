// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/cli/fix_file.dart';
import 'package:hardening/src/rules/function_body.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

@reflectiveTest
class FunctionBodyFormTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = FunctionBodyForm();
    super.setUp();
  }

  void test_callback_with_more_than_a_return() async {
    await assertNoDiagnostics(r'''
final a = [1].map((x) { print(x); return x; });
final b = [1].map((x) {
  // Why.
  return x;
});
final c = [1].forEach((x) { print(x); });
''');
  }

  void test_callback_with_only_a_return() async {
    await assertDiagnostics(
      r'''
final a = [1].map((x) { return x; });
''',
      [lint(22, 1)],
    );
  }

  void test_callback_with_the_short_form() async {
    await assertNoDiagnostics(r'''
final a = [1].map((x) => x);
''');
  }

  void test_function_in_a_function() async {
    await assertDiagnostics(
      r'''
void f() {
  int g() => 1;
  g();
}
''',
      [lint(21, 2)],
    );
  }

  void test_function_with_a_block() async {
    await assertNoDiagnostics(r'''
int f() {
  return 1;
}
''');
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
int f() => 1;
''');
  }

  void test_names() async {
    await assertDiagnostics(
      r'''
int f() => 1;
class A {
  int get a => 1;
  int b() => 1;
}
''',
      [lint(8, 2), lint(36, 2), lint(52, 2)],
    );
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(FunctionBodyFormTest);
  });

  group(
    'the fix',
    () {
      for (final (before, after) in [
        // With a value.
        ('int f() => 1;', 'int f() {\n  return 1;\n}'),
        ('int get a => 1; // Why.', 'int get a {\n  return 1;\n} // Why.'),
        ('class A {\n  factory A.b() => A();\n}', 'class A {\n  factory A.b() {\n    return A();\n  }\n}'),
        ('Future<int> f() async => g();', 'Future<int> f() async {\n  return g();\n}'),
        ('int f() => // Why.\n    1;', 'int f() {\n  // Why.\n  return 1;\n}'),
        // Without a value.
        ('void f() => g();', 'void f() {\n  g();\n}'),
        ('set a(int b) => c = b;', 'set a(int b) {\n  c = b;\n}'),
        ('int f() => throw g();', 'int f() {\n  throw g();\n}'),
        ('Future<void> f() async => await g();', 'Future<void> f() async {\n  await g();\n}'),
        ('Future<void> f() async => a = await g();', 'Future<void> f() async {\n  a = await g();\n}'),
        ('Future<void> f() => g();', 'Future<void> f() {\n  return g();\n}'),
        // A callback.
        ('final a = b((c) { return c; });', 'final a = b((c) => c);'),
        ('final a = b((c) async { return await c; });', 'final a = b((c) async => await c);'),
        // The next `..` would go in the short form.
        ('final a = b..c = () { return 1; }..d();', 'final a = b..c = (() => 1)..d();'),
        // One inside another.
        ('int f() => g(() { return h; });', 'int f() {\n  return g(() => h);\n}'),
      ]) {
        test(
          'writes ${after.replaceAll('\n', ' ')}',
          () {
            expect(_fixed('$before\n'), '$after\n');
            expect(_fixed('$after\n'), '$after\n');
          },
        );
      }

      test(
        'keeps what only a person can write',
        () {
          for (final source in [
            // At the start of a statement, `switch` is not a value.
            'void f(int a) => switch (a) {\n  _ => g(),\n};\n',
            'int f() => 1 /* Why. */;\n',
            // Without the type of `g()`, nothing tells if `=>` waits for a future.
            'Future<void> f() async => g();\n',
            'final a = b((c) {\n  // Why.\n  return c;\n});\n',
            '// ignore: hardening/function_body\nint f() => 1;\n',
          ]) {
            expect(_fixed(source), source);
          }
        },
      );
    },
  );
}

String _fixed(String source) {
  return fixFile(
    source,
    path: 'a.dart',
    rules: {'function_body'},
  );
}
