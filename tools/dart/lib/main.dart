/// The plugin: the analysis server reads the top-level [plugin].
library;

import 'package:analysis_server_plugin/plugin.dart';
import 'package:analysis_server_plugin/registry.dart';

import 'src/fixes/drop_else.dart';
import 'src/fixes/order_declarations.dart';
import 'src/fixes/sort_arguments.dart';
import 'src/fixes/sort_functions.dart';
import 'src/fixes/sort_parameters.dart';
import 'src/rules/catch_only_exception.dart';
import 'src/rules/declaration_order.dart';
import 'src/rules/no_else.dart';
import 'src/rules/no_forced_value.dart';
import 'src/rules/no_ignored_result.dart';
import 'src/rules/no_positional_record_getter.dart';
import 'src/rules/record_only_in_extension_type.dart';
import 'src/rules/short_comments.dart';
import 'src/rules/sorted_arguments.dart';
import 'src/rules/sorted_cases.dart';
import 'src/rules/sorted_functions.dart';
import 'src/rules/sorted_parameters.dart';
import 'src/rules/throw_only_error.dart';
import 'src/rules/typed_identifier.dart';
import 'src/rules/typedef_only_for_function.dart';

final plugin = HardeningPlugin();

class HardeningPlugin extends Plugin {
  @override
  String get name => 'hardening';

  @override
  void register(PluginRegistry registry) {
    registry
      ..registerFixForRule(DeclarationOrder.code, OrderDeclarations.new)
      ..registerFixForRule(NoElse.code, DropElse.new)
      ..registerFixForRule(SortedArguments.code, SortArguments.new)
      ..registerFixForRule(SortedFunctions.code, SortFunctions.new)
      ..registerFixForRule(SortedParameters.code, SortParameters.new)
      ..registerLintRule(CatchOnlyException())
      ..registerLintRule(DeclarationOrder())
      ..registerLintRule(NoElse())
      ..registerLintRule(NoForcedValue())
      ..registerLintRule(NoIgnoredResult())
      ..registerLintRule(NoPositionalRecordGetter())
      ..registerLintRule(RecordOnlyInExtensionType())
      ..registerLintRule(ShortComments())
      ..registerLintRule(SortedArguments())
      ..registerLintRule(SortedCases())
      ..registerLintRule(SortedFunctions())
      ..registerLintRule(SortedParameters())
      ..registerLintRule(ThrowOnlyError())
      ..registerLintRule(TypedIdentifier())
      ..registerLintRule(TypedefOnlyForFunction());
  }
}
