package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.DIRECTIVE
import me.kevinlot.hardening.kotlin.ElementType
import me.kevinlot.hardening.kotlin.Emit
import me.kevinlot.hardening.kotlin.HardeningRule
import me.kevinlot.hardening.kotlin.RuleName
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.com.intellij.psi.PsiComment
import org.jetbrains.kotlin.com.intellij.psi.util.PsiTreeUtil

/** The most lines a comment can have. */
const val MAX_COMMENT_LINES = 2

/** The start or the end of a comment on a line: it is not text. */
private val PREFIX = Regex("^(/\\*+|\\*/|\\*|//)\\s?")

/** Checks the rule prompts-export/apply-guidelines-generated/rules/short-comments.md of Hardening. Code blocks do not count. */
// hardening-rule: short-comments
class ShortCommentsRule : HardeningRule(
    ruleName = RuleName("short_comments"),
) {
    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        if (node.elementType != ElementType.FILE) return
        val text = node.text
        for (block in blocks(node, text)) {
            val lines = countedLines(block)
            if (lines <= MAX_COMMENT_LINES) continue
            emit(block.first().textRange.startOffset, "This comment has $lines lines; the most is $MAX_COMMENT_LINES", false)
        }
    }

    /** The comments of the file, in blocks: `//` lines that follow each other. Any other comment is a block of its own. */
    private fun blocks(
        file: ASTNode,
        text: String,
    ): List<List<PsiComment>> {
        val blocks = mutableListOf<MutableList<PsiComment>>()
        for (comment in PsiTreeUtil.collectElementsOfType(file.psi, PsiComment::class.java).sortedBy { it.textOffset }) {
            val previous = blocks
                .lastOrNull()
                ?.last()
            val joins = previous != null
                && isLine(previous, text)
                && isLine(comment, text)
                && line(text, comment.textOffset) == line(text, previous.textOffset) + 1
            if (joins) {
                blocks
                    .last()
                    .add(comment)
                continue
            }
            blocks.add(mutableListOf(comment))
        }
        return blocks
    }

    /** A `//` comment alone on its line. A comment after code explains only that line. */
    private fun isLine(
        comment: PsiComment,
        text: String,
    ): Boolean {
        val lineStart = text.lastIndexOf('\n', comment.textOffset - 1) + 1
        return comment.text.startsWith("//") && text.substring(lineStart, comment.textOffset).isBlank()
    }

    private fun line(
        text: String,
        offset: Int,
    ): Int {
        return text
            .subSequence(0, offset)
            .count { it == '\n' }
    }
}

/** The lines of [block] a reader reads: no directive, no code block, no line with only the start or the end. */
fun countedLines(block: List<PsiComment>): Int {
    var count = 0
    var inCode = false
    for (line in block.flatMap { it.text.lines() }.map { it.trim() }) {
        val body = line.replaceFirst(PREFIX, "")
        if (body.startsWith("```")) {
            inCode = !inCode
            continue
        }
        if (inCode || DIRECTIVE.containsMatchIn(line)) continue
        if (body.isEmpty() && (line.startsWith("/*") || line.endsWith("*/"))) continue
        count++
    }
    return count
}
