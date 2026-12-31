/// The order that order-dart.md gives is the order of the plugin.
library;

import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:hardening/src/rules/declaration_order.dart';
import 'package:hardening/src/rules/sorted_functions.dart';
import 'package:test/test.dart';

/// The code of each place of a section, by its text in the rule. `N` is the
/// name.
const _places = {
  'Class body': {
    'Constructors and factories': ['C.N();', 'factory C.N() => C();'],
    'Fields': ['final int N;'],
    'Getters and setters': ['int get N => 1;', 'set N(int value) {}'],
    'Methods and operators': ['void N() {}'],
  },
  'Fields': {
    '`static const`': ['static const N = 1;'],
    'Other `static` fields': ['static final N = 1;'],
    '`late` fields': ['late int N;'],
    'Fields with an initializer': ['final N = 1;'],
    'Fields without an initializer': ['final int N;'],
  },
  'File': {
    '`typedef`': ['typedef N = void Function();'],
    '`extension type`, each one followed by its extensions': ['extension type N(int i) {}'],
    'Variables': ['const N = 1;'],
    'Functions': ['void N() {}'],
    'Types, each one followed by its extensions': ['class N {}'],
    'Extensions of the types that the file does not declare': ['extension N on int {}'],
  },
  'Getters and setters': {
    '`static`': ['static int get N => 1;'],
    '`static`, private': ['static int get _N => 1;'],
    'Abstract: a getter without a body': ['int get N;'],
    'Public, with `@override`': ['int get N => 1;', '@override int get N => 1;'],
    '`@protected`': ['@protected int get N => 1;'],
    'Private': ['int get _N => 1;'],
  },
  'Methods': {
    '`static`': ['static void N() {}'],
    '`static`, private': ['static void _N() {}'],
    'Abstract: a method without a body': ['void N();'],
    'Public, with `@override`': ['void N() {}', '@override void N() {}'],
    'Operators, by their symbol': ['bool operator <(C other) => true;'],
    '`@protected`': ['@protected void N() {}'],
    'Private': ['void _N() {}'],
  },
  'Types': {
    '`sealed class`': ['sealed class N {}'],
    '`abstract interface class` and `interface class`': ['abstract interface class N {}', 'interface class N {}'],
    '`abstract class`, also with `base` or `final`': [
      'abstract class N {}',
      'abstract base class N {}',
      'abstract final class N {}',
    ],
    '`base class`': ['base class N {}'],
    '`mixin class`': ['mixin class N {}'],
    '`mixin`': ['mixin N {}'],
    '`enum`': ['enum N { v }'],
    '`final class`': ['final class N {}'],
    '`class`': ['class N {}'],
  },
};

/// Its place is a rule of the language: the plugin does not check it.
const _values = 'The values of an `enum`';

final _rule = File('../../prompts-export/apply-guidelines-generated/rules/order-dart.md').readAsStringSync();

void main() {
  for (final MapEntry(key: section, value: codes) in _places.entries) {
    test(
      'the section $section gives the order of the plugin',
      () {
        final places = [
          for (final place in _placesOf(section))
            if (!place.startsWith(_values)) place,
        ];
        expect(places, unorderedEquals(codes.keys));
        final variants = [
          for (final (index, place) in places.indexed)
            [
              for (final code in codes[place] ?? fail('No code for $place.'))
                // The names go down: only the place can give the order.
                code.replaceAll('N', String.fromCharCode(122 - index)),
            ],
        ];
        final inFile = section == 'File' || section == 'Types';
        for (var i = 1; i < variants.length; i++) {
          for (final first in variants[i - 1]) {
            for (final second in variants[i]) {
              expect(
                _isInOrder([first, second], inFile: inFile),
                isTrue,
              );
              expect(
                _isInOrder([second, first], inFile: inFile),
                isFalse,
              );
            }
          }
        }
      },
    );
  }

  test(
    'the example is in the order of the plugin',
    () {
      final example =
          RegExp(
            r'## Example\n\n```dart\n(.*?)```',
            dotAll: true,
          ).firstMatch(_rule)?.group(1) ??
          fail('No example in the rule.');
      expect(
        _isInOrder([example], inFile: true),
        isTrue,
      );
    },
  );
}

bool _isInOrder(
  List<String> codes, {
  required bool inFile,
}) {
  final body = codes.join('\n');
  final unit = parseString(content: inFile ? body : 'abstract class C {\n$body\n}').unit;
  for (final container in containers(unit)) {
    final functions = functionsOf(container);
    final isSorted =
        _same(
          declarationsOf(container),
          orderedDeclarations(container),
        ) &&
        _same(functions, sortedFunctions(functions));
    if (!isSorted) return false;
  }
  return true;
}

/// The places of [section], from its table or from its list. The text of a
/// place stops at its first full stop.
List<String> _placesOf(String section) {
  final text = _rule.split('\n## $section\n')[1].split('\n## ').first;
  return [
    for (final match in RegExp(
      r'^(?:\| \d+ \| ([^|]*) \||\d+\. (.*)$)',
      multiLine: true,
    ).allMatches(text))
      (match.group(1) ?? match.group(2) ?? '').split(RegExp(r'\.( |$)')).first,
  ];
}

bool _same<T>(
  List<T> a,
  List<T> b,
) {
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
