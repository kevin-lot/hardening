package me.kevinlot.hardening.kotlin

import java.io.File

/**
 * Formats the files, or only checks them without [write], and gives the number of problems. The limit of the arguments
 * is one of the [active] rules.
 */
fun formatFiles(
    files: List<SourceFile>,
    write: Boolean,
    active: ActiveRules = ActiveRules(null),
): Int {
    return problems(
        files,
    ) { file, text ->
        when (val outcome = formatted(
            File(file.path).name,
            unixLines(text),
            file.width,
            active,
        )) {
            is Outcome.Err -> {
                println("${file.path}: no format: ${outcome.failure.message}")
                1
            }
            is Outcome.Ok -> formatFile(file, text, outcome.value, write)
        }
    }
}

/** The [code] in the layout of Hardening. */
fun formatted(
    name: String,
    code: String,
    width: LineWidth,
    active: ActiveRules = ActiveRules(null),
): Outcome<String, FixFailure> {
    val limit = if (active.has(ONE_ARGUMENT_PER_LINE)) ArgumentLimit.DEFAULT else ArgumentLimit.NONE
    return when (val file = parseWhole(name, code)) {
        is Outcome.Err -> file
        is Outcome.Ok -> Outcome.Ok(layout(code, width, limit))
    }
}

/** Writes or reports the file when [text] is not [expected], and gives the number of problems. */
private fun formatFile(
    file: SourceFile,
    text: String,
    expected: String,
    write: Boolean,
): Int {
    if (text == expected) return 0
    if (write) {
        File(file.path).writeText(expected)
        return 0
    }
    println("${file.path}: not in the layout of Hardening: run local:apply-rules-to-target in Hardening")
    return 1
}
