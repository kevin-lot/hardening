package me.kevinlot.hardening.kotlin

import org.jetbrains.kotlin.com.intellij.psi.PsiComment
import org.jetbrains.kotlin.com.intellij.psi.PsiElement
import org.jetbrains.kotlin.com.intellij.psi.PsiWhiteSpace
import org.jetbrains.kotlin.com.intellij.psi.util.PsiTreeUtil
import org.jetbrains.kotlin.lexer.KtTokens
import org.jetbrains.kotlin.psi.KtAnnotationEntry
import org.jetbrains.kotlin.psi.KtCallElement
import org.jetbrains.kotlin.psi.KtClassBody
import org.jetbrains.kotlin.psi.KtConstructor
import org.jetbrains.kotlin.psi.KtDeclaration
import org.jetbrains.kotlin.psi.KtEnumEntry
import org.jetbrains.kotlin.psi.KtFile
import org.jetbrains.kotlin.psi.KtModifierList
import org.jetbrains.kotlin.psi.KtNamedFunction
import org.jetbrains.kotlin.psi.KtParameter
import org.jetbrains.kotlin.psi.KtParameterList
import org.jetbrains.kotlin.psi.KtStringTemplateEntry
import org.jetbrains.kotlin.psi.KtTypeParameter
import org.jetbrains.kotlin.psi.KtValueArgument

/** The most rounds of the layout: a call gets its place before the calls in its arguments. */
private const val MAX_ROUNDS = 100

/** The longest call, with its callback, that keeps its arguments on one line. */
private const val MAX_WIDTH = 140

private val CLOSERS = setOf(KtTokens.GT, KtTokens.RBRACKET, KtTokens.RPAR)

/** A directive for a tool, not text for the reader: it stays on its line. jbang reads `///usr/bin/env` and `//DEPS`. */
val DIRECTIVE = Regex("^(//\\s*(@formatter:|hardening-rule: |noinspection )|///usr/bin/env |//[A-Z][A-Z_]+ )")

/** The nodes whose items have commas, and where Kotlin permits a trailing comma. */
private val LISTS =
    setOf(
        "COLLECTION_LITERAL_EXPRESSION",
        "DESTRUCTURING_DECLARATION",
        "INDICES",
        "TYPE_ARGUMENT_LIST",
        "TYPE_PARAMETER_LIST",
        "VALUE_ARGUMENT_LIST",
        "VALUE_PARAMETER_LIST",
    )

/** The layout of [code], once no rule changes it. What no rule names stays as the author wrote it. */
// hardening-rule: kotlin-layout
fun layout(code: String): String {
    var current = code
    repeat(MAX_ROUNDS) {
        val next = apply(current, edits(current))
        if (next == current) return current
        current = next
    }
    error("the layout still changes after $MAX_ROUNDS rounds")
}

/** Each annotation of a declaration goes on its own line. The annotations of a parameter, of a type or of an expression stay. */
private fun annotationLines(
    code: String,
    file: KtFile,
): List<Edit> =
    PsiTreeUtil.findChildrenOfType(file, KtAnnotationEntry::class.java)
        .filter { isOnDeclaration(it) && startsLine(code, it.parent.textRange.startOffset) }
        .mapNotNull { lineBreak(after = it, text = "\n" + indent(code, it.textRange.startOffset)) }

/** Applies [edits] from the end, so that the next offsets do not move. */
private fun apply(
    code: String,
    edits: List<Edit>,
): String {
    val out = StringBuilder(code)
    for (edit in edits.sortedByDescending { it.start }) out.replace(edit.start, edit.end, edit.text)
    return out.toString()
}

/** Each argument of [call] goes on its own line, and the lines of an argument move with it. */
private fun argumentLines(
    code: String,
    call: KtCallElement,
): List<Edit> {
    val list = call.valueArgumentList ?: return emptyList()
    val open = list.leftParenthesis ?: return emptyList()
    val close = list.rightParenthesis ?: return emptyList()
    val outer = indent(code, open.textRange.startOffset)
    val lines =
        list.arguments.flatMap { argument ->
            val line = lineBreak(after = previousCode(argument), text = "\n$outer    ") ?: return@flatMap emptyList()
            val moved = outer.length + 4 - indent(code, argument.textRange.startOffset).length
            listOf(line) + shift(argument, moved)
        }
    return lines + listOfNotNull(lineBreak(after = previousCode(close), text = "\n$outer"))
}

/** The edits of the calls that are too long. A call in the arguments of another one waits: its place changes. */
private fun callLines(
    code: String,
    file: KtFile,
): List<Edit> {
    val edits = mutableListOf<Edit>()
    var end = 0
    for (call in PsiTreeUtil.findChildrenOfType(file, KtCallElement::class.java)) {
        if (call.textRange.startOffset < end || !isTooLong(code, call)) continue
        val lines = argumentLines(code, call)
        if (lines.isEmpty()) continue
        edits += lines
        end = call.textRange.endOffset
    }
    return edits
}

/** The edits of one round. The calls wait for the other rules: their edits can touch the same line breaks. */
private fun edits(code: String): List<Edit> {
    val file = parse("layout.kts", code)
    val vertical = PsiTreeUtil.findChildrenOfType(file, KtParameterList::class.java).filter { isVertical(it) }
    // The commas come last: at the same offset, the last edit goes before the line break.
    val edits = annotationLines(code, file) + vertical.flatMap { parameterLines(code, it) } + trailingCommas(code, file, vertical)
    if (edits.isNotEmpty()) return edits
    return callLines(code, file)
}

private fun inComment(leaf: PsiElement): Boolean = PsiTreeUtil.getParentOfType(leaf, PsiComment::class.java, false) != null

/** The spaces at the start of the line of [offset]. */
private fun indent(
    code: String,
    offset: Int,
): String = code.substring(code.lastIndexOf('\n', offset - 1) + 1).takeWhile { it == ' ' }

private fun isOnDeclaration(entry: KtAnnotationEntry): Boolean {
    val owner = (entry.parent as? KtModifierList)?.parent
    return owner is KtDeclaration && owner !is KtParameter && owner !is KtTypeParameter
}

/** A call with 2 arguments or more, the callback too, that is over [MAX_WIDTH] when it is on one line. A string stays on its line. */
private fun isTooLong(
    code: String,
    call: KtCallElement,
): Boolean {
    if (call is KtAnnotationEntry || call.valueArguments.size < 2) return false
    if (PsiTreeUtil.getParentOfType(call, KtStringTemplateEntry::class.java) != null) return false
    val start = call.textRange.startOffset
    // The text without the line breaks and the trailing commas: the length is the same before and after the fix.
    val line = call.text.replace(Regex("\\s+"), " ").replace(Regex("(?<=[(\\[]) |,? (?=[)\\]])"), "")
    return start - code.lastIndexOf('\n', start - 1) - 1 + line.length > MAX_WIDTH
}

/** A function or a constructor with 2 parameters or more has one parameter on each line. */
private fun isVertical(list: KtParameterList): Boolean =
    (list.parent is KtConstructor<*> || list.parent is KtNamedFunction) && list.parameters.size > 1

private fun leaves(root: PsiElement): Sequence<PsiElement> = generateSequence(PsiTreeUtil.firstChild(root)) { PsiTreeUtil.nextLeaf(it) }

/** Puts [text] between [after] and the next code. A comment there keeps its place. */
private fun lineBreak(
    after: PsiElement,
    text: String,
): Edit? {
    val offset = after.textRange.endOffset
    val next = PsiTreeUtil.nextLeaf(after) ?: return null
    if (inComment(next)) return null
    if (next !is PsiWhiteSpace) return Edit(end = offset, start = offset, text = text)
    val following = PsiTreeUtil.nextLeaf(next)
    if (next.text == text || following == null || inComment(following)) return null
    return Edit(end = next.textRange.endOffset, start = offset, text = text)
}

/** Each parameter of [list] goes on its own line, and the parenthesis too. */
private fun parameterLines(
    code: String,
    list: KtParameterList,
): List<Edit> {
    val open = list.leftParenthesis ?: return emptyList()
    val close = list.rightParenthesis ?: return emptyList()
    val outer = "\n" + indent(code, open.textRange.startOffset)
    val last = previousCode(close)
    val commas = list.node.getChildren(null).filter { it.elementType == KtTokens.COMMA }.map { it.psi }
    val lines = (listOf(open) + commas).filter { it != last }.mapNotNull { lineBreak(after = it, text = "$outer    ") }
    return lines + listOfNotNull(lineBreak(after = last, text = outer))
}

private fun previousCode(leaf: PsiElement): PsiElement =
    generateSequence(PsiTreeUtil.prevLeaf(leaf)) { PsiTreeUtil.prevLeaf(it) }.first { it !is PsiWhiteSpace && !inComment(it) }

/** Moves the lines of [argument] after the first one by [spaces]. The text of a string stays. */
private fun shift(
    argument: KtValueArgument,
    spaces: Int,
): List<Edit> =
    leaves(argument)
        .takeWhile { it.textRange.startOffset < argument.textRange.endOffset }
        .filter { it is PsiWhiteSpace && '\n' in it.text }
        .map {
            val width = it.text.substringAfterLast('\n').length + spaces
            val text = it.text.substringBeforeLast('\n') + "\n" + " ".repeat(maxOf(0, width))
            Edit(end = it.textRange.endOffset, start = it.textRange.startOffset, text = text)
        }
        .toList()

/** True when only spaces come before [offset] in its line. */
private fun startsLine(
    code: String,
    offset: Int,
): Boolean = code.substring(code.lastIndexOf('\n', offset - 1) + 1, offset).isBlank()

/** A list on more lines ends with a comma: a list whose closing token starts a line, a [vertical] list, and the entries of an enum. */
private fun trailingCommas(
    code: String,
    file: KtFile,
    vertical: List<KtParameterList>,
): List<Edit> {
    val closers = leaves(file).filter { it.node.elementType in CLOSERS && it.parent.node.elementType.toString() in LISTS }
    val cut = closers.filter { it.parent in vertical || startsLine(code, it.textRange.startOffset) }
    val enums =
        PsiTreeUtil.findChildrenOfType(file, KtClassBody::class.java)
            .filter { body -> body.children.lastOrNull { it !is PsiComment } is KtEnumEntry }
            .mapNotNull { it.rBrace }
            .filter { startsLine(code, it.textRange.startOffset) }
    return (cut + enums)
        .map { previousCode(it) }
        .filter { it.text !in setOf(",", ";", "(", "[", "<", "{") }
        .map { Edit(end = it.textRange.endOffset, start = it.textRange.endOffset, text = ",") }
        .toList()
}

/** A text to put in the place of a range. An empty range is an insertion. */
private data class Edit(
    val end: Int,
    val start: Int,
    val text: String,
)
