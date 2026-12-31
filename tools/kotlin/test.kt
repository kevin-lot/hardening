///usr/bin/env jbang "$0" "$@" ; exit $?
//KOTLIN 2.4.21
//DEPS org.ec4j.core:ec4j-core:1.2.0
//DEPS org.jetbrains.kotlin:kotlin-compiler-embeddable:2.3.20
//DEPS org.junit.platform:junit-platform-console-standalone:6.1.3
//COMPILE_OPTIONS -opt-in=org.jetbrains.kotlin.K1Deprecation -Xreturn-value-checker=full -Xwarning-level=RETURN_VALUE_NOT_USED:error -Xwarning-level=RETURN_VALUE_NOT_USED_COERCION:error
//RUNTIME_OPTIONS --sun-misc-unsafe-memory-access=allow
//SOURCES src/me/kevinlot/hardening/kotlin/*.kt src/me/kevinlot/hardening/kotlin/rules/*.kt
//SOURCES test/me/kevinlot/hardening/kotlin/*.kt test/me/kevinlot/hardening/kotlin/rules/*.kt

// Runs the tests of the Kotlin tool of Hardening with JUnit.

import kotlin.system.exitProcess
import org.junit.platform.console.ConsoleLauncher

fun main() {
    val arguments = arrayOf(
        "execute",
        "--select-package=me.kevinlot.hardening.kotlin",
        "--details=summary",
        "--disable-banner",
    )
    exitProcess(
        ConsoleLauncher.run(
            System.out.writer().let { java.io.PrintWriter(it) },
            java.io.PrintWriter(System.err),
            *arguments,
        ).exitCode,
    )
}
