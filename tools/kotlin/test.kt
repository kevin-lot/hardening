///usr/bin/env jbang "$0" "$@" ; exit $?
//DEPS org.junit.platform:junit-platform-console-standalone:6.1.3
//SOURCES src/me/kevinlot/hardening/kotlin/*.kt src/me/kevinlot/hardening/kotlin/rules/*.kt
//SOURCES test/me/kevinlot/hardening/kotlin/*.kt test/me/kevinlot/hardening/kotlin/rules/*.kt

// Runs the tests of the Kotlin programs of Hardening with JUnit.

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
