/// The plugin: the analysis server reads the top-level [plugin].
library;

import 'package:analysis_server_plugin/plugin.dart';
import 'package:analysis_server_plugin/registry.dart';

import 'src/fixes/cut_comment.dart';
import 'src/fixes/drop_else.dart';
import 'src/fixes/order_declarations.dart';
import 'src/fixes/sort_arguments.dart';
import 'src/fixes/sort_functions.dart';
import 'src/fixes/sort_parameters.dart';
import 'src/fixes/sort_shows.dart';
import 'src/fixes/split_import.dart';
import 'src/fixes/write_function_body.dart';
import 'src/fixes/write_last_comma.dart';
import 'src/rules/catch_only_exception.dart';
import 'src/rules/declaration_order.dart';
import 'src/rules/function_body.dart';
import 'src/rules/named_parameters.dart';
import 'src/rules/no_effect_in_value.dart';
import 'src/rules/no_else.dart';
import 'src/rules/no_forced_value.dart';
import 'src/rules/no_ignored_result.dart';
import 'src/rules/no_positional_record_getter.dart';
import 'src/rules/no_show_of_all_names.dart';
import 'src/rules/one_argument_per_line.dart';
import 'src/rules/one_import.dart';
import 'src/rules/record_only_in_extension_type.dart';
import 'src/rules/short_comments.dart';
import 'src/rules/sorted_arguments.dart';
import 'src/rules/sorted_cases.dart';
import 'src/rules/sorted_functions.dart';
import 'src/rules/sorted_parameters.dart';
import 'src/rules/sorted_shows.dart';
import 'src/rules/throw_only_error.dart';
import 'src/rules/typed_identifier.dart';
import 'src/rules/typedef_only_for_function.dart';

final plugin = HardeningPlugin();

class HardeningPlugin extends Plugin {
  @override
  String get name {
    return 'hardening';
  }

  @override
  void register(PluginRegistry registry) {
    registry
      ..registerFixForRule(
        DeclarationOrder.code,
        OrderDeclarations.new,
      )
      ..registerFixForRule(
        FunctionBodyForm.blockCode,
        WriteFunctionBody.new,
      )
      ..registerFixForRule(
        FunctionBodyForm.shortCode,
        WriteFunctionBody.new,
      )
      ..registerFixForRule(NoElse.code, DropElse.new)
      ..registerFixForRule(
        OneArgumentPerLine.code,
        WriteLastComma.new,
      )
      ..registerFixForRule(OneImport.code, SplitImport.new)
      ..registerFixForRule(ShortComments.widthCode, CutComment.new)
      ..registerFixForRule(SortedArguments.code, SortArguments.new)
      ..registerFixForRule(SortedFunctions.code, SortFunctions.new)
      ..registerFixForRule(
        SortedParameters.code,
        SortParameters.new,
      )
      ..registerFixForRule(SortedShows.code, SortShows.new)
      ..registerLintRule(CatchOnlyException())
      ..registerLintRule(DeclarationOrder())
      ..registerLintRule(FunctionBodyForm())
      ..registerLintRule(NamedParameters())
      ..registerLintRule(NoEffectInValue())
      ..registerLintRule(NoElse())
      ..registerLintRule(NoForcedValue())
      ..registerLintRule(NoIgnoredResult())
      ..registerLintRule(NoPositionalRecordGetter())
      ..registerLintRule(NoShowOfAllNames())
      ..registerLintRule(OneArgumentPerLine())
      ..registerLintRule(OneImport())
      ..registerLintRule(RecordOnlyInExtensionType())
      ..registerLintRule(ShortComments())
      ..registerLintRule(SortedArguments())
      ..registerLintRule(SortedCases())
      ..registerLintRule(SortedFunctions())
      ..registerLintRule(SortedParameters())
      ..registerLintRule(SortedShows())
      ..registerLintRule(ThrowOnlyError())
      ..registerLintRule(TypedIdentifier())
      ..registerLintRule(TypedefOnlyForFunction());
  }
}
