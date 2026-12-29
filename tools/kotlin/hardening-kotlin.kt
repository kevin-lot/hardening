///usr/bin/env jbang "$0" "$@" ; exit $?
//KOTLIN 2.4.21
//DEPS org.jetbrains.kotlin:kotlin-compiler-embeddable:2.3.20
//COMPILE_OPTIONS -opt-in=org.jetbrains.kotlin.K1Deprecation -Xreturn-value-checker=full -Xwarning-level=RETURN_VALUE_NOT_USED:error -Xwarning-level=RETURN_VALUE_NOT_USED_COERCION:error
//RUNTIME_OPTIONS --sun-misc-unsafe-memory-access=allow
//SOURCES src/me/kevinlot/hardening/kotlin/*.kt src/me/kevinlot/hardening/kotlin/rules/*.kt

// The Kotlin tool of Hardening: its rules and its layout. jbang builds it from these sources.
// The parser of the compiler is KotlinCoreEnvironment, whose API is marked K1. Usage: fix|check [--rules=<rule>,…] <files…>

import kotlin.system.exitProcess
import me.kevinlot.hardening.kotlin.ActiveRules
import me.kevinlot.hardening.kotlin.RuleName
import me.kevinlot.hardening.kotlin.exitCode
import me.kevinlot.hardening.kotlin.run

private const val RULES_OPTION = "--rules="

fun main(args: Array<String>) {
    val mode = args.firstOrNull()
    if (mode != "fix" && mode != "check") {
        System
            .err
            .println("usage: hardening-kotlin.kt fix|check [--rules=<rule>,…] <files…>")
        exitProcess(2)
    }
    val write = mode == "fix"
    val (options, paths) = args.drop(1).partition { it.startsWith(RULES_OPTION) }
    val names = options
        .firstOrNull()
        ?.removePrefix(RULES_OPTION)
        ?.split(",")
        ?.map { RuleName(it) }
        ?.toSet()
    val code = exitCode(problems = run(paths, write = write, active = ActiveRules(names)), write = write)
    if (code != 0) exitProcess(code)
}
