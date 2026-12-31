package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.ElementType
import me.kevinlot.hardening.kotlin.Emit
import me.kevinlot.hardening.kotlin.HardeningRule
import me.kevinlot.hardening.kotlin.LineWidth
import me.kevinlot.hardening.kotlin.RuleName
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.com.intellij.openapi.util.TextRange
import org.jetbrains.kotlin.com.intellij.psi.PsiElement
import org.jetbrains.kotlin.com.intellij.psi.util.PsiTreeUtil
import org.jetbrains.kotlin.psi.KtImportList
import org.jetbrains.kotlin.psi.KtPackageDirective
import org.jetbrains.kotlin.psi.KtStringTemplateExpression

val LINE_WIDTH = RuleName("line_width")

/** The signs that can follow a text at the end of its line. */
private val TEXT_END = Regex("[ ,;)\\]}]*")

/**
 * Reports the code that the layout could not cut. Checks prompts-export/apply-guidelines-generated/rules/line-width.md.
 */
// hardening-rule: line-width
class LineWidthRule(
    private val width: LineWidth,
) : HardeningRule(
    ruleName = LINE_WIDTH,
) {
    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        if (node.elementType != ElementType.FILE) return
        val texts = PsiTreeUtil
            .findChildrenOfType(
                node.psi,
                KtStringTemplateExpression::class.java,
            )
            .map { it.textRange }
        val names = namesAndComments(node.psi)
        var start = 0
        for (line in node.text.lines()) {
            val range = TextRange(start, start + line.length)
            start = range.endOffset + 1
            if (line.length <= width.value || names.any { it.intersectsStrict(range) }) continue
            if (texts.any { endsWithText(line, range, it) }) continue
            val offset = range.startOffset + line.indexOfFirst { !it.isWhitespace() }
            emit(
                offset,
                "This line has ${line.length} characters; the most is ${width.value}: give a name to a part of it",
                false,
            )
        }
    }

    /**
     * Whether [text] is the end of [line], at [range]: the reader sees the code before it. A raw string has more lines.
     */
    private fun endsWithText(
        line: String,
        range: TextRange,
        text: TextRange,
    ): Boolean {
        if (!text.intersectsStrict(range)) return false
        if (text.startOffset < range.startOffset || text.endOffset >= range.endOffset) return true
        return TEXT_END.matches(line.substring(text.endOffset - range.startOffset))
    }

    /**
     * The places that no one can cut: an import, a name between backticks. The rule short-comments has the comments.
     */
    private fun namesAndComments(file: PsiElement): List<TextRange> {
        val imports = PsiTreeUtil.findChildrenOfAnyType(
            file,
            KtImportList::class.java,
            KtPackageDirective::class.java,
        )
        val names = PsiTreeUtil
            .collectElements(
                file,
            ) { it.firstChild == null && it.text.startsWith('`') }
            .toList()
        val comments = commentBlocks(file)
            .flatten()
            .filter { isAlone(it, file.text) }
        return (imports + names + comments).map { it.textRange }
    }
}
