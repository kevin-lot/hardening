///usr/bin/env jbang "$0" "$@" ; exit $?
//SOURCES src/me/kevinlot/hardening/kotlin/*.kt src/me/kevinlot/hardening/kotlin/rules/*.kt

// Corrects the Kotlin code with the rules of Hardening. check-kotlin-rules reports what stays, after the format. A file
// that the program cannot correct is not a failure: the caller keeps the others.

import me.kevinlot.hardening.kotlin.applyRules
import me.kevinlot.hardening.kotlin.commandLine
import me.kevinlot.hardening.kotlin.filesForRules

fun main(args: Array<String>) {
    val command = commandLine(args.toList())
    val _ = applyRules(filesForRules(command), command.active)
}
