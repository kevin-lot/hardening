///usr/bin/env jbang "$0" "$@" ; exit $?
//KOTLIN 2.4.21
//DEPS org.ec4j.core:ec4j-core:1.2.0
//DEPS org.jetbrains.kotlin:kotlin-compiler-embeddable:2.3.20
//COMPILE_OPTIONS -opt-in=org.jetbrains.kotlin.K1Deprecation -Xreturn-value-checker=full -Xwarning-level=RETURN_VALUE_NOT_USED:error -Xwarning-level=RETURN_VALUE_NOT_USED_COERCION:error
//RUNTIME_OPTIONS --sun-misc-unsafe-memory-access=allow
//SOURCES src/me/kevinlot/hardening/kotlin/*.kt src/me/kevinlot/hardening/kotlin/rules/*.kt

// The Kotlin tool of Hardening: its rules and its layout. jbang builds it from these sources.
// The parser of the compiler is KotlinCoreEnvironment, whose API is marked K1.

import kotlin.system.exitProcess
import me.kevinlot.hardening.kotlin.ActiveRules
import me.kevinlot.hardening.kotlin.LineWidth
import me.kevinlot.hardening.kotlin.Outcome
import me.kevinlot.hardening.kotlin.RuleName
import me.kevinlot.hardening.kotlin.SourceFile
import me.kevinlot.hardening.kotlin.exitCode
import me.kevinlot.hardening.kotlin.needsWidth
import me.kevinlot.hardening.kotlin.run
import me.kevinlot.hardening.kotlin.sourceFiles

private const val RULES_OPTION = "--rules="
private const val WIDTH_OPTION = "--width="

fun main(args: Array<String>) {
    val mode = args.firstOrNull()
    if (mode != "fix" && mode != "check") {
        System
            .err
            .println("usage: hardening-kotlin.kt fix|check [--rules=<rule>,…] [--width=<characters>] <files…>")
        exitProcess(2)
    }
    val write = mode == "fix"
    val (options, paths) = args.drop(1).partition { it.startsWith("--") }
    val names = option(options, RULES_OPTION)
        ?.split(",")
        ?.map { RuleName(it) }
        ?.toSet()
    val active = ActiveRules(names)
    val code = exitCode(
        problems = run(
            files(paths, active, options),
            active = active,
            write = write,
        ),
        write = write,
    )
    if (code != 0) exitProcess(code)
}

/**
 * The files with their width. The tool stops when `.editorconfig` does not give it, or gives another one than the
 * option.
 */
private fun files(
    paths: List<String>,
    active: ActiveRules,
    options: List<String>,
): List<SourceFile> {
    if (!needsWidth(active)) return paths.map { SourceFile(it, LineWidth.NONE) }
    val wanted = option(options, WIDTH_OPTION)
        ?.toIntOrNull()
        ?.let { LineWidth(it) }
    return when (val files = sourceFiles(paths, wanted)) {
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
