///usr/bin/env jbang "$0" "$@" ; exit $?
//KOTLIN 2.4.21
//DEPS com.facebook:ktfmt:0.64
//DEPS org.junit.platform:junit-platform-console-standalone:6.1.3
//COMPILE_OPTIONS -opt-in=org.jetbrains.kotlin.K1Deprecation
//RUNTIME_OPTIONS --sun-misc-unsafe-memory-access=allow
//SOURCES src/me/kevinlot/hardening/kotlin/*.kt src/me/kevinlot/hardening/kotlin/rules/*.kt
//SOURCES test/me/kevinlot/hardening/kotlin/*.kt test/me/kevinlot/hardening/kotlin/rules/*.kt

// Runs the tests of the Kotlin tool of Hardening with JUnit.

import kotlin.system.exitProcess
import org.junit.platform.console.ConsoleLauncher

fun main() {
    val arguments = arrayOf("execute", "--select-package=me.kevinlot.hardening.kotlin", "--details=summary", "--disable-banner")
    exitProcess(
        ConsoleLauncher.run(System.out.writer().let { java.io.PrintWriter(it) }, java.io.PrintWriter(System.err), *arguments).exitCode
    )
}
