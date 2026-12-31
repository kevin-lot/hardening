/// Finds the `Result` of a project: the type of rule typed-errors.
library;

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

/// Whether a value of [type] loses a result when [wanted] takes it: a result
/// that goes into `void`, or a function that gives one.
bool dropsResult({
  required DartType? type,
  required DartType? wanted,
}) {
  if (isVoid(wanted)) return isResult(type);
  if (wanted is! FunctionType || type is! FunctionType) return false;
  return isVoid(wanted.returnType) && isResult(type.returnType);
}

/// Whether [type] is the `Result` of a project, one of its cases, or a future
/// of them. The project declares it: `sealed class Result<T, F>`.
bool isResult(DartType? type) {
  if (type is TypeParameterType) return isResult(type.bound);
  if (type is! InterfaceType) return false;
  if (type.isDartAsyncFuture || type.isDartAsyncFutureOr) {
    final value = type.typeArguments.first;
    return isResult(value) || _holdsResult(value);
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

/// Whether [type] is a list or a record with a result, such as the ones of
/// `Future.wait` and of `(a, b).wait`.
bool _holdsResult(DartType type) {
  if (type is RecordType) {
    final fields = [...type.positionalFields, ...type.namedFields];
    return fields.any((field) => isResult(field.type));
  }
  if (type is! InterfaceType) return false;
  return [
    type,
    ...type.allSupertypes,
  ].any((each) => each.isDartCoreIterable && isResult(each.typeArguments.firstOrNull));
}
