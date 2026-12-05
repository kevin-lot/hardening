package me.kevinlot.hardening.ktlint

/** How many lines at the top of a file can hold the mark. */
private const val HEADER_LINES = 10

/** The folder where Gradle tools (KSP, kapt, protobuf) write code. */
private const val GENERATED_FOLDER = "/build/generated/"

/** The mark of a generated file, such as `// GENERATED CODE - DO NOT MODIFY`. */
private val MARK = Regex("//.*GENERATED.*DO NOT (EDIT|MODIFY)")

/** Whether the file at [path] is generated: its folder first, then its mark. A tool writes it again. */
fun isGenerated(
    content: String,
    path: String,
): Boolean {
    if (path.replace('\\', '/').contains(GENERATED_FOLDER)) return true
    return content.lineSequence().take(HEADER_LINES).any { MARK.containsMatchIn(it) }
}
