// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/cli/fix_file.dart';
import 'package:hardening/src/rules/one_argument_per_line.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

/// The functions that the examples call.
const _functions = '''
int f(
  Object a, [
  Object? b,
]) {
  return 0;
}
''';

/// 19 characters: two of them with their comma have 40.
const _name = "'aaaaaaaaaaaaaaaaa'";

@reflectiveTest
class OneArgumentPerLineTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = OneArgumentPerLine();
    super.setUp();
  }

  void test_call_in_a_call() async {
    await _assertLists('''
final a = f(f^($_name, $_name));
final b = f(f(f^($_name, $_name)));
final c = f(B.of^($_name + $_name));
final d = f(
  f(
    $_name,
    $_name,
  ),
);
final e = f(B.of($_name).join($_name).join(1));
class B {
  B.of(Object a);
  B join(Object a) {
    return this;
  }
}
''');
  }

  void test_callback_counts() async {
    await _assertLists('''
final a = f^(1, () { print(1); print(2); print(3); print(4); });
final b = f(1, () { print(1); });
''');
  }

  void test_more_than_40_characters() async {
    await _assertLists('''
final a = f^($_name, $_name + 'b');
final b = f($_name, $_name);
final c = f($_name + $_name + $_name);
''');
  }

  void test_parameters() async {
    await _assertLists('''
void g^(int a, int b) {}
void h^({int? a, int? b}) {}
void i(int a) {}
void j(
  int a, {
  int? b,
}) {}
void k(void Function(int a, int b) c) {}
final l = (int a, int b) => a + b;
class A {
  A^(int a, int b);
  void m^(int a, int b) {}
}
''');
  }

  void test_short_list_on_more_lines() async {
    await _assertLists('''
final a = f(
  1,
  2,
);
''');
  }

  void test_string_and_annotation() async {
    await _assertLists('''
final a = '\${f($_name, 'b' + $_name)}';
@Deprecated($_name $_name $_name)
void g() {}
''');
  }

  /// The rule reports the parenthesis after each `^` of [code], and nothing else.
  Future<void> _assertLists(String code) async {
    final marked = '$_functions$code';
    await assertDiagnostics(
      marked.replaceAll('^', ''),
      [
        // Each mark before a place moves it by one character.
        for (final (index, mark) in '^'.allMatches(marked).indexed) lint(mark.start - index, 1),
      ],
    );
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(OneArgumentPerLineTest);
  });

  String fixed(String source) {
    return fixFile(
      source,
      path: 'a.dart',
      rules: {'one_argument_per_line'},
    );
  }

  test(
    'puts the last comma',
    () {
      expect(
        fixed('final a = f($_name, $_name + 1);\n'),
        'final a = f($_name, $_name + 1,);\n',
      );
      expect(
        fixed('final a = f(g($_name + $_name)); // Why.\n'),
        'final a = f(g($_name + $_name,)); // Why.\n',
      );
      expect(
        fixed('final a = f(p.G($_name + $_name));\n'),
        'final a = f(p.G($_name + $_name,));\n',
      );
      expect(
        fixed('final a = f(p.g($_name + $_name));\n'),
        'final a = f(p.g($_name + $_name));\n',
      );
      expect(
        fixed('void f({int? a, int? b}) {}\n'),
        'void f({int? a, int? b,}) {}\n',
      );
    },
  );

  test(
    'removes the last comma of a short list',
    () {
      expect(
        fixed('final a = f(\n  1,\n  2,\n);\n'),
        'final a = f(\n  1,\n  2\n);\n',
      );
    },
  );

  test(
    'keeps the comma of a list that does not fit on one line',
    () {
      for (final list in [
        '(\n  // Why.\n  1,\n  2,\n)',
        '(\n  () {\n    print(1);\n  },\n)',
        '(\n  1,\n  2,\n)${' + 1' * 30}',
      ]) {
        final source = 'final a = f$list;\n';
        expect(fixed(source), source);
      }
    },
  );

  test(
    'puts the statement of a cut if in a block',
    () {
      expect(
        fixed('void f() {\n  if (g($_name, $_name + 1)) return;\n  if (g(1, 2)) return;\n}\n'),
        'void f() {\n  if (g($_name, $_name + 1,)) { return; }\n  if (g(1, 2)) return;\n}\n',
      );
    },
  );

  test(
    'keeps an if whose callback has two parameters',
    () {
      const source = 'void f() {\n  if (g((a, b) => a)) return;\n}\n';
      expect(fixed(source), source);
    },
  );

  test(
    'keeps what an ignore comment turns off',
    () {
      const source = '// ignore: hardening/one_argument_per_line, why\nvoid f(int a, int b) {}\n';
      expect(fixed(source), source);
    },
  );
}
