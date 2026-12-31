// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/edit.dart';
import 'package:hardening/src/fixes/order_declarations.dart';
import 'package:hardening/src/rules/declaration_order.dart';
import 'package:hardening/src/rules/sorted_functions.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

@reflectiveTest
class DeclarationOrderTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = DeclarationOrder();
    super.setUp();
  }

  void test_class_in_order() async {
    await assertNoDiagnostics(r'''
class C {
  C(this.x);
  factory C.zero() => C(0);
  static const y = 1;
  static final z = [1];
  late final int w = x;
  final u = <int>[];
  final t = 2;
  final int x;
  int get v => x;
  set v(int value) {}
  void m() {}
}
''');
  }

  void test_extension_after_its_type() async {
    await assertDiagnostics(
      r'''
extension E on A {}
class A {}
''',
      [lint(10, 1)],
    );
  }

  void test_extension_before_a_class() async {
    await assertDiagnostics(
      r'''
extension E on int {}
class A {}
''',
      [lint(10, 1)],
    );
  }

  void test_field_after_a_method() async {
    await assertDiagnostics(
      r'''
class C {
  void m() {}
  final int x = 1;
}
''',
      [lint(17, 1)],
    );
  }

  void test_file_in_order() async {
    await assertNoDiagnostics(r'''
typedef T = int;
extension type I(int i) {}
extension IX on I {}
const x = 1;
final y = 2;
sealed class S {}
mixin M {}
enum B { b }
class A {}
extension AX on A {}
extension AY on A? {}
class _P {}
extension E on int {}
extension F on String {}
void f() {}
''');
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
class B {}
class A {}
''');
  }

  void test_getter_after_a_method() async {
    await assertDiagnostics(
      r'''
class C {
  void m() {}
  int get x => 1;
}
''',
      [lint(17, 1)],
    );
  }

  void test_private_types_after_public_types() async {
    await assertNoDiagnostics(r'''
class B {}
class _A {}
''');
  }

  void test_static_const_before_an_instance_field() async {
    await assertDiagnostics(
      r'''
class C {
  final int x;
  static const y = 1;
  C(this.x);
}
''',
      [lint(22, 1)],
    );
  }

  void test_types_not_sorted() async {
    await assertDiagnostics(
      r'''
class B {}
class A {}
''',
      [lint(6, 1)],
    );
  }
}

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(DeclarationOrderTest);
  });

  group(
    'the fix',
    () {
      test(
        'keeps a file with a comment before a declaration as it is',
        () {
          expect(
            _fixed('// Why B.\nclass B {}\n\nclass A {}\n'),
            isNull,
          );
        },
      );

      test(
        'keeps the blank lines of short fields, and adds one for others',
        () {
          expect(
            _fixed(
              'class C {\n  final int a;\n  final int b;\n\n'
              '  static const c = 1;\n  static const d = 2;\n  void m() {}\n'
              '  C(this.a, this.b);\n}\n',
              inClass: true,
            ),
            'class C {\n  C(this.a, this.b);\n\n'
            '  static const c = 1;\n  static const d = 2;\n\n'
            '  final int a;\n  final int b;\n\n  void m() {}\n}\n',
          );
        },
      );

      test(
        'keeps the short fields of one group together',
        () {
          expect(
            _fixed(
              'class C {\n  C();\n\n  final int _c;\n  final int _a;\n'
              '  final int b;\n  bool _d = false;\n}\n',
              inClass: true,
            ),
            'class C {\n  C();\n\n  bool _d = false;\n\n'
            '  final int b;\n  final int _a;\n  final int _c;\n}\n',
          );
        },
      );

      test(
        'moves the constructors before the fields and the methods',
        () {
          expect(
            _fixed(
              'class C {\n  void m() {}\n\n  final int x;\n\n  C(this.x);\n}\n',
              inClass: true,
            ),
            'class C {\n  C(this.x);\n\n  final int x;\n\n  void m() {}\n}\n',
          );
        },
      );

      test(
        'sorts the types in their places, extensions at the end',
        () {
          expect(
            _fixed('extension on int {}\n\nclass B {}\n\nvoid f() {}\n\nclass A {}\n'),
            'class A {}\n\nclass B {}\n\nextension on int {}\n\nvoid f() {}\n',
          );
        },
      );
    },
  );
}

/// [source] after the fix on the file, or on its first class.
String? _fixed(
  String source, {
  bool inClass = false,
}) {
  final unit = parseString(content: source).unit;
  final container = inClass ? containers(unit)[1] : unit;
  final edits = orderDeclarationsEdits(container, source);
  if (edits == null) return null;
  var text = source;
  // From the end: the offsets before stay right.
  for (final Edit(:range, text: replacement) in edits.reversed) {
    text = text.replaceRange(range.offset, range.end, replacement);
  }
  return text;
}
