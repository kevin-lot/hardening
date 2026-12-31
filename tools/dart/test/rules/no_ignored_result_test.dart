// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/rules/no_ignored_result.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

/// The start of each code: a `Result`, and the functions that give one.
const _start = '''
import 'dart:async';

sealed class Result<T, F> {}

final class Ok<T, F> extends Result<T, F> {}

Ok<int, String> ok() => Ok();

Result<int, String> now() => Ok();

Future<Result<int, String>> save() async => Ok();

void run(void Function() f, {Future<void> Function()? g}) {}
''';

@reflectiveTest
class NoIgnoredResultTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = NoIgnoredResult();
    super.setUp();
  }

  void test_another_type() async {
    await assertNoDiagnostics('''
class Result<T> {}

sealed class Other<T, F> {}

Result<int> f() => Result();

Other<int, int>? g() => null;

void h() {
  f();
  g();
}
''');
  }

  void test_assigned_function() async {
    await _reports(
      code: 'void f(void Function() a) {\n  a = save;\n}',
      reported: 'save',
    );
  }

  void test_async_function() async {
    await _reports(
      code: 'Future<void> f() async => await save();',
      reported: 'await save()',
    );
  }

  void test_awaited() async {
    await _reports(
      code: 'void f() async {\n  await save();\n}',
      reported: 'await save()',
    );
  }

  void test_block_closure() async {
    await _reports(
      code: 'void f() => run(() {}, g: () {\n  return save();\n});',
      reported: '() {\n  return save();\n}',
    );
  }

  void test_branches() async {
    await _reports(
      code: 'void f(void Function()? a) => run(a ?? save);',
      reported: 'save',
    );
  }

  void test_cascade() async {
    await _reports(
      code:
          'class C {\n  Result<int, String> m() => now();\n}\n'
          'C f() => C()..m();',
      reported: '..m()',
    );
  }

  void test_case_of_a_result() async {
    await _reports(
      code: 'void f() {\n  ok();\n}',
      reported: 'ok()',
    );
  }

  void test_closure() async {
    await _reports(
      code: 'void f() => run(() => save());',
      reported: 'save()',
    );
  }

  void test_closure_in_the_place_of_a_void_future() async {
    await _reports(
      code: 'void f() => run(() {}, g: () => save());',
      reported: '() => save()',
    );
  }

  void test_default_value() async {
    await _reports(
      code: 'void f({void Function() a = save}) {}',
      reported: 'save',
    );
  }

  void test_default_value_of_a_field() async {
    await _reports(
      code: 'class C {\n  C({this.a = save});\n  final void Function() a;\n}',
      reported: 'save',
    );
  }

  void test_field_initializer() async {
    await _reports(
      code: 'class C {\n  C() : a = save;\n  final void Function() a;\n}',
      reported: 'save',
    );
  }

  void test_function_in_the_place_of_a_void_function() async {
    await _reports(
      code: 'void f() => run(save);',
      reported: 'save',
    );
  }

  void test_function_in_the_place_of_a_void_future() async {
    await _reports(
      code: 'void f() => run(() {}, g: save);',
      reported: 'save',
    );
  }

  void test_future_of_a_record() async {
    await _reports(
      code:
          'Future<(int, Result<int, String>)> both() async => (1, now());\n'
          'void f() async {\n  await both();\n}',
      reported: 'await both()',
    );
  }

  void test_future_of_results() async {
    await _reports(
      code:
          'Future<List<Result<int, String>>> all() async => [];\n'
          'void f() async {\n  await all();\n}',
      reported: 'await all()',
    );
  }

  void test_generated_file() async {
    await assertNoDiagnostics(
      '// GENERATED CODE - DO NOT MODIFY BY HAND\n$_start'
      'void f() {\n  now();\n}\n',
    );
  }

  void test_ignore() async {
    // The false SDK of the tests has no `ignore`.
    await _reports(
      code:
          'extension on Future<Object> {\n  void ignore() {}\n}\n\n'
          'void f() {\n  save().ignore();\n}',
      reported: 'save().ignore()',
    );
  }

  void test_later_read() async {
    await assertNoDiagnostics('''
$_start
Future<Result<int, String>> f(Future<void> stop) async {
  final saved = save();
  print(<Future<void>>[saved, stop]);
  return saved;
}
''');
  }

  void test_later_read_after_a_break() async {
    await assertNoDiagnostics('''
$_start
Future<Object> f(bool a) async {
  final saved = save();
  while (a) {
    unawaited(saved);
    break;
  }
  run(() {
    unawaited(saved);
    return;
  });
  return saved;
}
''');
  }

  void test_later_read_after_a_return() async {
    await _reports(
      after: 'unawaited(',
      code:
          'Future<Object?> f(bool a) async {\n  final saved = save();\n'
          '  if (a) {\n    unawaited(saved);\n    return null;\n  }\n'
          '  return saved;\n}',
      reported: 'saved',
    );
  }

  void test_later_read_after_a_return_in_a_case() async {
    await _reports(
      after: 'unawaited(',
      code:
          'Future<Object?> f(int a) async {\n  final saved = save();\n'
          '  switch (a) {\n    case 1:\n      unawaited(saved);\n'
          '      return null;\n  }\n  return saved;\n}',
      reported: 'saved',
    );
  }

  void test_later_read_after_a_write() async {
    await _reports(
      after: 'unawaited(',
      code:
          'Future<Object> f() {\n  var saved = save();\n  unawaited(saved);\n'
          '  saved = save();\n  return saved;\n}',
      reported: 'saved',
    );
  }

  void test_later_read_in_a_write() async {
    await assertNoDiagnostics('''
$_start
Future<Object> f(Future<Result<int, String>> Function(Object) next) {
  var saved = save();
  unawaited(saved);
  saved = next(saved);
  return saved;
}
''');
  }

  void test_later_read_in_another_branch() async {
    await _reports(
      after: 'unawaited(',
      code:
          'void f(bool a) async {\n  final saved = save();\n'
          '  if (a) {\n    unawaited(saved);\n  } else {\n'
          '    print(await saved);\n  }\n}',
      reported: 'saved',
    );
  }

  void test_later_read_in_another_case() async {
    await _reports(
      after: 'unawaited(',
      code:
          'void f(int a) async {\n  final saved = save();\n  switch (a) {\n'
          '    case 1:\n      unawaited(saved);\n    case _:\n'
          '      print(await saved);\n  }\n}',
      reported: 'saved',
    );
  }

  void test_later_read_in_the_same_branch() async {
    await assertNoDiagnostics('''
$_start
Future<Object> f(bool a) async {
  final saved = save();
  if (a) {
    unawaited(saved);
    return saved;
  }
  if (!a) unawaited(saved);
  return saved;
}
''');
  }

  void test_later_read_of_a_parameter() async {
    await assertNoDiagnostics('''
$_start
Future<Object> f(Future<Result<int, String>> saved) {
  unawaited(saved);
  return saved;
}
''');
  }

  void test_later_read_that_drops() async {
    await _reports(
      code:
          'void f() async {\n  final saved = save();\n'
          '  unawaited(saved);\n  await saved;\n}',
      reported: 'await saved',
    );
  }

  void test_later_run_of_a_function() async {
    await _reports(
      after: 'run(',
      code:
          'void f() {\n  final later = () => save();\n  run(later);\n'
          '  print(later);\n}',
      reported: 'later',
    );
  }

  void test_later_write() async {
    await _reports(
      after: 'unawaited(',
      code:
          'void f() {\n  var saved = save();\n  unawaited(saved);\n'
          '  saved = save();\n}',
      reported: 'saved',
    );
  }

  void test_list_literal() async {
    await _reports(
      code: 'List<void Function()> f(bool a) => [if (a) save];',
      reported: 'save',
    );
  }

  void test_list_of_results() async {
    await assertNoDiagnostics('''
$_start
void f(List<Result<int, String>> results) {
  results..add(now());
}
''');
  }

  void test_loop_update() async {
    await _reports(
      code: 'void f() {\n  for (var i = 0; i < 2; save()) {}\n}',
      reported: 'save()',
    );
  }

  void test_map_literal() async {
    await _reports(
      code: "Map<String, void Function()> f = {'a': save};",
      reported: 'save',
    );
  }

  void test_method() async {
    await _reports(
      code: 'class C {\n  void m() => now();\n}',
      reported: 'now()',
    );
  }

  void test_not_awaited() async {
    await _reports(
      code: 'void f() {\n  save();\n}',
      reported: 'save()',
    );
  }

  void test_read() async {
    await assertNoDiagnostics('''
$_start
Future<Result<int, String>> f() async {
  Result<int, String> result = now();
  result = await save();
  run(() => result = now());
  print(switch (result) {
    Ok() => 1,
  });
  return save();
}
''');
  }

  void test_read_before() async {
    await _reports(
      code:
          'void f() async {\n  final saved = save();\n  print(await saved);\n'
          '  unawaited(saved);\n}',
      reported: 'saved',
    );
  }

  void test_return_in_a_void_future() async {
    await _reports(
      code: 'Future<void> f() {\n  return save();\n}',
      reported: 'save()',
    );
  }

  void test_returned_function() async {
    await _reports(
      code: 'void Function() f() => save;',
      reported: 'save',
    );
  }

  void test_switch_branch() async {
    await _reports(
      code: 'void f(int a) => run(switch (a) {\n  1 => () {},\n  _ => (save),\n});',
      reported: 'save',
    );
  }

  void test_unawaited() async {
    await _reports(
      code: 'void f() {\n  unawaited(save());\n}',
      reported: 'save()',
    );
  }

  void test_unread_parameter() async {
    await _reports(
      code: 'void f() {\n  save().then((_) {});\n}',
      reported: '_',
    );
  }

  void test_variable_of_a_void_function() async {
    await _reports(
      code: 'void Function() f = save;',
      reported: 'save',
    );
  }

  void test_wildcard() async {
    await _reports(
      code: 'void f() {\n  final _ = now();\n}',
      reported: '_ = now()',
    );
  }

  /// The only finding in [code] is on the last [reported], or on the one just
  /// [after] a text.
  Future<void> _reports({
    required String code,
    required String reported,
    String after = '',
  }) async {
    final source = '$_start\n$code\n';
    final start = source.lastIndexOf('$after$reported') + after.length;
    await assertDiagnostics(source, [lint(start, reported.length)]);
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(NoIgnoredResultTest);
  });
}
