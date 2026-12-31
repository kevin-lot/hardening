///usr/bin/env jbang "$0" "$@" ; exit $?
//SOURCES src/me/kevinlot/hardening/kotlin/*.kt src/me/kevinlot/hardening/kotlin/rules/*.kt

// Writes the Kotlin code in the layout of Hardening. With --check, it only reports the files that are not in it.
// A file that does not parse stays as it is, and its message is not a failure of the format.

import kotlin.system.exitProcess
import me.kevinlot.hardening.kotlin.commandLine
import me.kevinlot.hardening.kotlin.filesWithWidth
import me.kevinlot.hardening.kotlin.formatFiles

private const val CHECK_OPTION = "--check"

fun main(args: Array<String>) {
    val command = commandLine(args.toList())
    val write = CHECK_OPTION !in args
    val problems = formatFiles(
        filesWithWidth(command),
        write,
        command.active,
    )
    if (!write && problems > 0) exitProcess(1)
}
