// The versions and the options of all the programs: jbang reads them in each source.
//KOTLIN 2.4.21
//DEPS org.ec4j.core:ec4j-core:1.2.0
//DEPS org.jetbrains.kotlin:kotlin-compiler-embeddable:2.3.20
//COMPILE_OPTIONS -opt-in=org.jetbrains.kotlin.K1Deprecation -Xreturn-value-checker=full -Xwarning-level=RETURN_VALUE_NOT_USED:error -Xwarning-level=RETURN_VALUE_NOT_USED_COERCION:error
//RUNTIME_OPTIONS --sun-misc-unsafe-memory-access=allow

package me.kevinlot.hardening.kotlin

import kotlin.system.exitProcess

private const val RULES_OPTION = "--rules="
private const val WIDTH_OPTION = "--width="

/** What the arguments of a program give. */
data class CommandLine(
    val active: ActiveRules,
    val paths: List<String>,
    /** The width that `.editorconfig` must give. */
    val wanted: LineWidth?,
)

/** Reads [args]: `[--rules=<rule>,…] [--width=<characters>] <files…>`. */
fun commandLine(args: List<String>): CommandLine {
    val (options, paths) = args.partition { it.startsWith("--") }
    val names = option(options, RULES_OPTION)
        ?.split(",")
        ?.map { RuleName(it) }
        ?.toSet()
    return CommandLine(
        active = ActiveRules(names),
        paths = paths,
        wanted = option(options, WIDTH_OPTION)
            ?.toIntOrNull()
            ?.let { LineWidth(it) },
    )
}

/** The files of [command] for its rules. They have no width when no active rule reads it. */
fun filesForRules(command: CommandLine): List<SourceFile> {
    if (needsWidth(command.active)) return filesWithWidth(command)
    return command
        .paths
        .map { SourceFile(it, LineWidth.NONE) }
}

/** The files of [command] with their width. The program stops when `.editorconfig` gives none, or another one. */
fun filesWithWidth(command: CommandLine): List<SourceFile> {
    return when (val files = sourceFiles(command.paths, command.wanted)) {
        is Outcome.Err -> {
            println(files.failure.message)
            exitProcess(2)
        }
        is Outcome.Ok -> files.value
    }
}

private fun option(
    options: List<String>,
    name: String,
): String? {
    return options
        .firstOrNull { it.startsWith(name) }
        ?.removePrefix(name)
}
