// Test names of test_reflective_loader start with test_.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:hardening/src/fixes/order_declarations.dart';
import 'package:hardening/src/rules/declaration_order.dart';
import 'package:hardening/src/rules/sorted_functions.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(DeclarationOrderTest);
  });

  group('the fix', () {
    test('keeps a file with a comment before a declaration as it is', () {
      expect(_fixed('// Why B.\nclass B {}\n\nclass A {}\n'), isNull);
    });

    test('moves the constructors before the fields and the methods', () {
      expect(
        _fixed(
          'class C {\n  void m() {}\n\n  final int x;\n\n  C(this.x);\n}\n',
          inClass: true,
        ),
        'class C {\n  C(this.x);\n\n  final int x;\n\n  void m() {}\n}\n',
      );
    });

    test('sorts the types in their places, extensions at the end', () {
      expect(
        _fixed(
          'extension on int {}\n\nclass B {}\n\nvoid f() {}\n\nclass A {}\n',
        ),
        'class A {}\n\nvoid f() {}\n\nclass B {}\n\nextension on int {}\n',
      );
    });
  });
}

/// [source] after the fix on the file, or on its first class.
String? _fixed(String source, {bool inClass = false}) {
  final unit = parseString(content: source).unit;
  final container = inClass ? containers(unit)[1] : unit;
  final edits = orderDeclarationsEdits(container, source);
  if (edits == null) return null;
  var text = source;
  // From the end: the offsets before stay right.
  for (final (range, replacement) in edits.reversed) {
    text = text.replaceRange(range.offset, range.end, replacement);
  }
  return text;
}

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
  final int x;
  static const y = 1;
  void m() {}
}
''');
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
const x = 1;
class A {}
void f() {}
enum B { b }
mixin M {}
extension E on int {}
extension F on String {}
''');
  }

  void test_generated_file() async {
    await assertNoDiagnostics(r'''
// GENERATED CODE - DO NOT MODIFY BY HAND
class B {}
class A {}
''');
  }

  void test_private_types_after_public_types() async {
    await assertNoDiagnostics(r'''
class B {}
class _A {}
''');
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
