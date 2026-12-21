package me.kevinlot.hardening.kotlin

import com.facebook.ktfmt.format.Formatter
import com.facebook.ktfmt.format.TrailingCommaManagementStrategy
import org.jetbrains.kotlin.com.intellij.psi.PsiComment
import org.jetbrains.kotlin.com.intellij.psi.PsiElement
import org.jetbrains.kotlin.com.intellij.psi.PsiWhiteSpace
import org.jetbrains.kotlin.com.intellij.psi.util.PsiTreeUtil
import org.jetbrains.kotlin.lexer.KtTokens

/** The end of a sentence, or a list of the next line: the two `//` lines stay apart. */
private const val LINE_END = ".:!?;)"

private const val LIST_START = "-*#@`|0123456789"

/** The tokens after a trailing comma. */
private val CLOSERS = setOf(")", "]", ">", "->", "}", ";")

/** A directive for a tool, not text for the reader: it stays on its line. jbang reads `///usr/bin/env` and `//DEPS`. */
val DIRECTIVE = Regex("^(//\\s*(@formatter:|hardening-rule: |noinspection )|///usr/bin/env |//[A-Z][A-Z_]+ )")

/** The nodes where a line break separates statements or declarations: the breaks there stay. */
private val KEEP = setOf("BLOCK", "CLASS_BODY", "IMPORT_LIST", "PACKAGE_DIRECTIVE", "SCRIPT", "WHEN", "kotlin.FILE")

/**
 * The style of ktfmt for kotlinlang.org, at 140 columns. These two options remove the choices of the author: ktfmt adds and removes the
 * trailing commas, and it cuts the lambdas.
 */
private val OPTIONS =
    Formatter.KOTLINLANG_FORMAT.copy(
        maxWidth = 140,
        preserveLambdaBreaks = false,
        removeUnusedImports = false,
        trailingCommaManagementStrategy = TrailingCommaManagementStrategy.COMPLETE,
    )

/** The layout of [code]: the passes that remove the choices of the author, then ktfmt. */
// hardening-rule: kotlin-layout
fun layout(code: String): String = Formatter.format(OPTIONS, joinComments(flatten(stripTrailingCommas(code))))

/** Puts each text of [edits] in the place of its range, from the end, so that the next ranges do not move. */
private fun apply(code: String, edits: List<Pair<IntRange, String>>): String {
    val out = StringBuilder(code)
    for ((range, text) in edits.sortedByDescending { it.first.first }) out.replace(range.first, range.last + 1, text)
    return out.toString()
}

/** Removes each line break inside an expression or a list: ktfmt keeps a list on more lines when it is so. */
private fun flatten(code: String): String {
    val edits =
        leaves(parse("layout.kts", code))
            .filter { it is PsiWhiteSpace && '\n' in it.text }
            .filter { it.parent?.node?.elementType?.toString() !in KEEP }
            // Kotlin needs the line break before `get` or `set`: on one line, the accessor does not parse.
            .filter { it.nextSibling?.node?.elementType?.toString() != "PROPERTY_ACCESSOR" }
            .filter { !inComment(it) && !inComment(PsiTreeUtil.prevLeaf(it)) && !inComment(PsiTreeUtil.nextLeaf(it)) }
            .map { it.textRange.startOffset until it.textRange.endOffset to " " }
            .toList()
    return apply(code, edits)
}

private fun inComment(leaf: PsiElement?): Boolean = leaf is PsiComment || PsiTreeUtil.getParentOfType(leaf, PsiComment::class.java) != null

/** Joins the lines of a paragraph of `//` comments: ktfmt cuts a long line, but it never joins two. */
private fun joinComments(code: String): String {
    val edits = mutableListOf<Pair<IntRange, String>>()
    for (leaf in leaves(parse("layout.kts", code))) {
        if (leaf !is PsiComment || leaf.node.elementType != KtTokens.EOL_COMMENT) continue
        val space = PsiTreeUtil.nextLeaf(leaf) as? PsiWhiteSpace ?: continue
        val next = PsiTreeUtil.nextLeaf(space) as? PsiComment ?: continue
        if (next.node.elementType != KtTokens.EOL_COMMENT || space.text.count { it == '\n' } != 1) continue
        val first = leaf.text.removePrefix("//").trim()
        val second = next.text.removePrefix("//").trim()
        if (DIRECTIVE.containsMatchIn(leaf.text) || DIRECTIVE.containsMatchIn(next.text)) continue
        if (first.isEmpty() || second.isEmpty() || first.last() in LINE_END || second.first() in LIST_START) continue
        // The line break, the `//` and the spaces after it become one space.
        val end = next.textRange.startOffset + 2 + next.text.drop(2).takeWhile { it == ' ' }.length
        edits += (space.textRange.startOffset until end) to " "
    }
    return apply(code, edits)
}

private fun leaves(root: PsiElement): Sequence<PsiElement> = generateSequence(PsiTreeUtil.firstChild(root)) { PsiTreeUtil.nextLeaf(it) }

private fun nextCode(leaf: PsiElement): PsiElement? =
    generateSequence(PsiTreeUtil.nextLeaf(leaf)) { PsiTreeUtil.nextLeaf(it) }.firstOrNull { it !is PsiWhiteSpace && it !is PsiComment }

/** Removes each trailing comma: a trailing comma keeps its list on more lines. ktfmt adds it again where it cuts the list. */
private fun stripTrailingCommas(code: String): String {
    val edits =
        leaves(parse("layout.kts", code))
            .filter { it.node.elementType == KtTokens.COMMA && nextCode(it)?.text in CLOSERS }
            .map { it.textRange.startOffset until it.textRange.endOffset to "" }
            .toList()
    return apply(code, edits)
}
