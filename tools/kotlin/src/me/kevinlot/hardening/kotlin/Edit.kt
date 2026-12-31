package me.kevinlot.hardening.kotlin

import org.jetbrains.kotlin.com.intellij.psi.PsiElement
import org.jetbrains.kotlin.com.intellij.psi.PsiWhiteSpace
import org.jetbrains.kotlin.com.intellij.psi.util.PsiTreeUtil

/** A text to put in the place of a range. An empty range is an insertion. */
data class Edit(
    val end: Int,
    val start: Int,
    val text: String,
)

/**
 * Applies [edits] from the end, so that the next offsets do not move. An insertion goes before a replacement at the
 * same place.
 */
fun applyEdits(
    code: String,
    edits: List<Edit>,
): String {
    val out = StringBuilder(code)
    val fromEnd = edits.sortedWith(compareByDescending<Edit> { it.start }.thenByDescending { it.end })
    for (edit in fromEnd) out.replace(edit.start, edit.end, edit.text)
    return out.toString()
}

/** The spaces at the start of the line of [offset]. */
fun indent(
    code: String,
    offset: Int,
): String {
    return code
        .substring(code.lastIndexOf('\n', offset - 1) + 1)
        .takeWhile { it == ' ' }
}

/** The leaves of the tree from the first one of [root] to the end of the file. */
fun leaves(root: PsiElement): Sequence<PsiElement> {
    return generateSequence(
        PsiTreeUtil.firstChild(root),
    ) { PsiTreeUtil.nextLeaf(it) }
}

fun leaves(
    root: PsiElement,
    end: Int,
): Sequence<PsiElement> {
    return leaves(root).takeWhile { it.textRange.startOffset < end }
}

/** Moves the lines of [element] after the first one by [spaces]. The text of a string stays. */
fun shift(
    element: PsiElement,
    spaces: Int,
    end: Int = element.textRange.endOffset,
): List<Edit> {
    return leaves(element, end)
        .filter { it is PsiWhiteSpace && '\n' in it.text }
        .map {
            val width = it.text.substringAfterLast('\n').length + spaces
            val text = it.text.substringBeforeLast('\n') + "\n" + " ".repeat(maxOf(0, width))
            Edit(
                end = it.textRange.endOffset,
                start = it.textRange.startOffset,
                text = text,
            )
        }
        .toList()
}
