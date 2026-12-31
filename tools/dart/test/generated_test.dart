import 'package:hardening/src/generated.dart';
import 'package:test/test.dart';

void main() {
  test(
    'a .g.dart file is generated',
    () {
      expect(
        isGenerated(content: '', path: '/p/lib/a.g.dart'),
        isTrue,
      );
    },
  );

  test(
    'a file without a mark is not generated',
    () {
      expect(
        isGenerated(
          content: 'var generated = 1;\n',
          path: 'a.dart',
        ),
        isFalse,
      );
    },
  );

  test(
    'a mark after the first 10 lines does not count',
    () {
      final content = '${'\n' * 10}// GENERATED\n';
      expect(
        isGenerated(content: content, path: 'a.dart'),
        isFalse,
      );
    },
  );

  test(
    'each mark alone is enough',
    () {
      for (final mark in ['DO NOT EDIT', 'DO NOT MODIFY', 'GENERATED']) {
        expect(
          isGenerated(content: '// $mark\n', path: 'a.dart'),
          isTrue,
        );
      }
    },
  );
}
