package me.kevinlot.hardening.kotlin

import java.io.File
import org.jetbrains.kotlin.com.intellij.psi.PsiErrorElement
import org.jetbrains.kotlin.com.intellij.psi.util.PsiTreeUtil
import org.jetbrains.kotlin.psi.KtFile

/** Why a program cannot give a new text for a file. */
sealed interface FixFailure : Failure {
    data class NeverStable(
        val runs: Int,
    ) : FixFailure {
        override val message = "the fix still changes the file after $runs runs: two rules undo each other"
    }

    data class Parse(
        val description: String,
        val position: String,
    ) : FixFailure {
        override val message = "the code does not parse at $position: $description"
    }
}

/** The tree of [code]. The parser gives one for broken code too: a change of this tree could damage the file. */
fun parseWhole(
    name: String,
    code: String,
): Outcome<KtFile, FixFailure> {
    val file = parse(name, code)
    val broken = PsiTreeUtil.findChildOfType(file, PsiErrorElement::class.java) ?: return Outcome.Ok(file)
    return Outcome.Err(FixFailure.Parse(
        description = broken.errorDescription,
        position = position(code, broken.textRange.startOffset),
    ))
}

/** The line and the column of [offset], from 1. */
fun position(
    code: String,
    offset: Int,
): String {
    val before = code.substring(0, offset)
    return "${before.count { it == '\n' } + 1}:${offset - before.lastIndexOf('\n')}"
}

/** The number of problems that [visit] finds in the files of [files] that a person wrote. It reads the text of each. */
fun problems(
    files: List<SourceFile>,
    visit: (SourceFile, String) -> Int,
): Int {
    return files.sumOf { file ->
        val text = File(file.path).readText()
        if (isGenerated(
            content = unixLines(text),
            path = file.path,
        )) 0 else visit(file, text)
    }
}

/** The [text] with the line ends of Unix: the parser refuses those of Windows. */
fun unixLines(text: String): String {
    return text.replace("\r\n", "\n")
}
