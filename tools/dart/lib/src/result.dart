/// Finds the `Result` of a project: the type of rule typed-errors.
library;

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

/// Whether [type] is the `Result` of a project, one of its cases, or a future
/// of them. The project declares it: `sealed class Result<T, F>`.
bool isResult(DartType? type) {
  if (type is TypeParameterType) return isResult(type.bound);
  if (type is! InterfaceType) return false;
  if (type.isDartAsyncFuture || type.isDartAsyncFutureOr) {
    return isResult(type.typeArguments.first);
  }
  return [type, ...type.allSupertypes].any((each) {
    final element = each.element;
    return element is ClassElement &&
        element.isSealed &&
        element.name == 'Result' &&
        element.typeParameters.length == 2;
  });
}

/// Whether [type] is `void`, or a future of `void`: it drops each value.
bool isVoid(DartType? type) {
  if (type is VoidType) return true;
  if (type is! InterfaceType) return false;
  if (!type.isDartAsyncFuture && !type.isDartAsyncFutureOr) return false;
  return type.typeArguments.first is VoidType;
}
