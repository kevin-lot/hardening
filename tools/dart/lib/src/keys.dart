/// The keys that put the declarations in order, as rules/order-dart.md tells.
library;

import 'package:analyzer/dart/ast/ast.dart';

/// A key: numbers and texts, compared part by part.
typedef Key = List<Object>;

/// Compares two keys part by part. A key that is the start of the other comes
/// first.
int compareKeys(Key a, Key b) {
  for (var i = 0; i < a.length && i < b.length; i++) {
    final order = switch ((a[i], b[i])) {
      (final int x, final int y) => x.compareTo(y),
      (final String x, final String y) => x.compareTo(y),
      _ => 0,
    };
    if (order != 0) return order;
  }
  return a.length.compareTo(b.length);
}

/// Whether [node] has the annotation `@protected`.
bool isProtected(AnnotatedNode node) =>
    node.metadata.any((annotation) => annotation.name.name == 'protected');

/// The parts of a key for [name]: public before private, then the name
/// without case and without the first `_`. The case decides last.
Key nameKey(String name) {
  final plain = name.replaceFirst(RegExp('^_+'), '');
  return [if (name.startsWith('_')) 1 else 0, plain.toLowerCase(), plain];
}

/// [items] sorted by [key]; equal items keep their order.
List<T> stableSort<T>(List<T> items, Key Function(T) key) {
  final keys = [for (final item in items) key(item)];
  final indices = [for (var i = 0; i < items.length; i++) i]
    ..sort((a, b) {
      final order = compareKeys(keys[a], keys[b]);
      if (order != 0) return order;
      return a.compareTo(b);
    });
  return [for (final i in indices) items[i]];
}
