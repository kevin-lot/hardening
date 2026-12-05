/// The plugin: the analysis server reads the top-level [plugin].
library;

import 'package:analysis_server_plugin/plugin.dart';
import 'package:analysis_server_plugin/registry.dart';

import 'src/fixes/drop_else.dart';
import 'src/fixes/sort_arguments.dart';
import 'src/rules/no_else.dart';
import 'src/rules/short_comments.dart';
import 'src/rules/sorted_arguments.dart';

final plugin = HardeningPlugin();

class HardeningPlugin extends Plugin {
  @override
  String get name => 'hardening';

  @override
  void register(PluginRegistry registry) {
    registry
      ..registerFixForRule(NoElse.code, DropElse.new)
      ..registerFixForRule(SortedArguments.code, SortArguments.new)
      ..registerLintRule(NoElse())
      ..registerLintRule(ShortComments())
      ..registerLintRule(SortedArguments());
  }
}
