/// Finds the `Error` types of Dart: a bug, not an expected failure.
library;

import 'package:analyzer/dart/element/type.dart';

/// Whether [type] is an `Error` of `dart:core`, or a type that extends it.
bool isError(DartType? type) {
  if (type is TypeParameterType) return isError(type.bound);
  if (type is! InterfaceType) return false;
  return [type, ...type.allSupertypes].any(
    (each) => each.element.name == 'Error' && each.element.library.isDartCore,
  );
}
