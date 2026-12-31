///usr/bin/env jbang "$0" "$@" ; exit $?
//SOURCES src/me/kevinlot/hardening/kotlin/*.kt src/me/kevinlot/hardening/kotlin/rules/*.kt

// Reports the Kotlin code that is not as the rules of Hardening ask.

import kotlin.system.exitProcess
import me.kevinlot.hardening.kotlin.checkRules
import me.kevinlot.hardening.kotlin.commandLine
import me.kevinlot.hardening.kotlin.filesForRules

fun main(args: Array<String>) {
    val command = commandLine(args.toList())
    if (checkRules(filesForRules(command), command.active) > 0) exitProcess(1)
}
