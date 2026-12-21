///usr/bin/env jbang "$0" "$@" ; exit $?
//KOTLIN 2.4.21
//DEPS com.facebook:ktfmt:0.64
//COMPILE_OPTIONS -opt-in=org.jetbrains.kotlin.K1Deprecation
//RUNTIME_OPTIONS --sun-misc-unsafe-memory-access=allow
//SOURCES src/me/kevinlot/hardening/kotlin/*.kt src/me/kevinlot/hardening/kotlin/rules/*.kt

// The Kotlin tool of Hardening: its rules, then the layout of ktfmt. jbang builds it from these sources.
// The parser of ktfmt is KotlinCoreEnvironment, whose API is marked K1. Usage: fix|check <files…>

import kotlin.system.exitProcess
import me.kevinlot.hardening.kotlin.exitCode
import me.kevinlot.hardening.kotlin.run

fun main(args: Array<String>) {
    val mode = args.firstOrNull()
    if (mode != "fix" && mode != "check") {
        System.err.println("usage: hardening-kotlin.kt fix|check <files…>")
        exitProcess(2)
    }
    val write = mode == "fix"
    val code = exitCode(problems = run(args.drop(1), write = write), write = write)
    if (code != 0) exitProcess(code)
}
