package me.kevinlot.hardening.kotlin

import com.facebook.ktfmt.format.Formatter
import com.facebook.ktfmt.format.TrailingCommaManagementStrategy
import org.jetbrains.kotlin.com.intellij.psi.PsiComment
import org.jetbrains.kotlin.com.intellij.psi.PsiElement
import org.jetbrains.kotlin.com.intellij.psi.PsiWhiteSpace
import org.jetbrains.kotlin.com.intellij.psi.util.PsiTreeUtil
import org.jetbrains.kotlin.lexer.KtTokens
import org.jetbrains.kotlin.psi.KtAnnotationEntry
import org.jetbrains.kotlin.psi.KtConstructor
import org.jetbrains.kotlin.psi.KtDeclaration
import org.jetbrains.kotlin.psi.KtModifierList
import org.jetbrains.kotlin.psi.KtNamedFunction
import org.jetbrains.kotlin.psi.KtParameter
import org.jetbrains.kotlin.psi.KtParameterList
import org.jetbrains.kotlin.psi.KtTypeParameter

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

/** The layout of [code]: the passes that remove the choices of the author, then ktfmt, then the annotations on their own lines. */
// hardening-rule: kotlin-layout
fun layout(code: String): String = breakAnnotations(Formatter.format(OPTIONS, joinComments(flatten(stripTrailingCommas(code)))))

/** Puts each text of [edits] in the place of its range, from the end, so that the next ranges do not move. */
private fun apply(code: String, edits: List<Pair<IntRange, String>>): String {
    val out = StringBuilder(code)
    for ((range, text) in edits.sortedByDescending { it.first.first }) out.replace(range.first, range.last + 1, text)
    return out.toString()
}

/**
 * Puts each annotation of a declaration or of a parameter on its own line, after ktfmt: ktfmt joins them, and it has no option for this. An
 * annotation of a type or of an expression stays in its line.
 */
private fun breakAnnotations(code: String): String {
    val file = parse("layout.kts", code)
    val edits = mutableListOf<Pair<IntRange, String>>()
    for (list in PsiTreeUtil.findChildrenOfType(file, KtParameterList::class.java)) {
        if (list.parent !is KtNamedFunction && list.parent !is KtConstructor<*>) continue
        if ('\n' in list.text || list.parameters.none { it.annotationEntries.isNotEmpty() }) continue
        edits += (list.textRange.startOffset until list.textRange.endOffset) to cutList(code, list)
    }
    for (entry in PsiTreeUtil.findChildrenOfType(file, KtAnnotationEntry::class.java)) {
        val modifiers = entry.parent as? KtModifierList ?: continue
        val owner = modifiers.parent
        if (owner !is KtDeclaration || owner is KtTypeParameter || !startsLine(code, modifiers.textRange.startOffset)) continue
        val space = PsiTreeUtil.nextLeaf(entry) as? PsiWhiteSpace ?: continue
        if ('\n' in space.text) continue
        edits += (space.textRange.startOffset until space.textRange.endOffset) to "\n" + indent(code, entry.textRange.startOffset)
    }
    return apply(code, edits)
}

/** The parameter [list] with one parameter on each line, as ktfmt cuts a list that does not fit. */
private fun cutList(code: String, list: KtParameterList): String {
    val outer = indent(code, list.textRange.startOffset)
    val inner = "$outer    "
    val lines = list.parameters.map { inner + parameterText(indent = inner, parameter = it) + "," }
    return "(\n" + lines.joinToString("\n") + "\n$outer)"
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

/** The spaces at the start of the line of [offset]. */
private fun indent(code: String, offset: Int): String = code.substring(code.lastIndexOf('\n', offset - 1) + 1).takeWhile { it == ' ' }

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

/** The text of [parameter], with a line break and [indent] after each of its annotations. */
private fun parameterText(indent: String, parameter: KtParameter): String {
    val start = parameter.textRange.startOffset
    val edits =
        parameter.annotationEntries
            .mapNotNull { PsiTreeUtil.nextLeaf(it) as? PsiWhiteSpace }
            .map { (it.textRange.startOffset - start until it.textRange.endOffset - start) to "\n$indent" }
    return apply(parameter.text, edits)
}

/** True when only spaces come before [offset] in its line. */
private fun startsLine(code: String, offset: Int): Boolean = code.substring(code.lastIndexOf('\n', offset - 1) + 1, offset).isBlank()

/** Removes each trailing comma: a trailing comma keeps its list on more lines. ktfmt adds it again where it cuts the list. */
private fun stripTrailingCommas(code: String): String {
    val edits =
        leaves(parse("layout.kts", code))
            .filter { it.node.elementType == KtTokens.COMMA && nextCode(it)?.text in CLOSERS }
            .map { it.textRange.startOffset until it.textRange.endOffset to "" }
            .toList()
    return apply(code, edits)
}
