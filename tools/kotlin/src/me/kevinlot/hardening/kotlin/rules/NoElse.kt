package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.Finding
import me.kevinlot.hardening.kotlin.RuleName
import me.kevinlot.hardening.kotlin.TextRule
import me.kevinlot.hardening.kotlin.isSuppressed
import me.kevinlot.hardening.kotlin.parse
import org.jetbrains.kotlin.com.intellij.psi.PsiComment
import org.jetbrains.kotlin.com.intellij.psi.util.PsiTreeUtil
import org.jetbrains.kotlin.psi.KtBlockExpression
import org.jetbrains.kotlin.psi.KtBreakExpression
import org.jetbrains.kotlin.psi.KtCatchClause
import org.jetbrains.kotlin.psi.KtContainerNodeForControlStructureBody
import org.jetbrains.kotlin.psi.KtContinueExpression
import org.jetbrains.kotlin.psi.KtExpression
import org.jetbrains.kotlin.psi.KtFile
import org.jetbrains.kotlin.psi.KtFunctionLiteral
import org.jetbrains.kotlin.psi.KtIfExpression
import org.jetbrains.kotlin.psi.KtReturnExpression
import org.jetbrains.kotlin.psi.KtStringTemplateExpression
import org.jetbrains.kotlin.psi.KtThrowExpression
import org.jetbrains.kotlin.psi.KtTreeVisitorVoid
import org.jetbrains.kotlin.psi.KtTryExpression
import org.jetbrains.kotlin.psi.KtWhenEntry

/**
 * Checks the rule prompts-export/apply-guidelines-generated/rules/no-else.md. The fix removes the `else` when the `if`
 * branch leaves (`return`, `continue`, `break`, `throw`). An `if` whose value is used keeps its `else`.
 */
// hardening-rule: no-else
class NoElse : KtTreeVisitorVoid(), TextRule {
    private companion object {
        const val MESSAGE = "No `else` after an `if` statement: leave early in the `if` branch, then the main path"
    }

    // The ids of Hardening are the same in each language, as `no_else` in Dart.
    override val ruleName = RuleName("no_else")

    private val fixes = mutableListOf<Fix>()

    override val findings = mutableListOf<Finding>()

    @IgnorableReturnValue
    override fun run(
        file: KtFile,
        fix: Boolean,
    ): String {
        fixes.clear()
        findings.clear()
        file.accept(this)
        if (!fix || fixes.isEmpty()) return file.text
        var text = file.text
        // The inner statement first: its change moves the offsets of the outer one.
        val changes = mutableListOf<Change>()
        for (each in fixes.sortedByDescending { it.start }) {
            val moved = each.moved(changes)
            val replacement = dropElse(text, moved)
            text = text.substring(0, moved.start) + replacement + text.substring(moved.end)
            changes.add(Change(
                end = each.end,
                growth = replacement.length - (moved.end - moved.start),
            ))
        }
        return text
    }

    override fun visitIfExpression(expression: KtIfExpression) {
        super.visitIfExpression(expression)
        val elseKeyword = expression.elseKeyword ?: return
        if (expression.parent !is KtBlockExpression || givesValue(expression)) return
        if (expression.isSuppressed(ruleName)) return
        val then = expression.then
        val otherwise = expression.`else`
        val leaves = leaves(then)
        val message = if (leaves) MESSAGE else "$MESSAGE (the `if` branch does not leave: restructure it)"
        val fixable = leaves && then != null && otherwise != null
        findings += Finding(
            fixable = fixable,
            message = message,
            offset = elseKeyword.textOffset,
            rule = ruleName.value,
        )
        if (!fixable) return
        // The comments between the two branches, as `} // why` before `else`: the fix keeps them.
        val comments = PsiTreeUtil
            .collectElementsOfType(expression, PsiComment::class.java)
            .filter { it.textRange.startOffset >= then.textRange.endOffset }
            .filter { it.textRange.endOffset <= otherwise.textRange.startOffset }
            .sortedBy { it.textRange.startOffset }
            .map { it.text }
        fixes.add(Fix(
            comments = comments,
            end = expression.textRange.endOffset,
            isBlock = otherwise is KtBlockExpression,
            otherwise = otherwise.textRange.startOffset,
            start = expression.textRange.startOffset,
            thenEnd = then.textRange.endOffset,
        ))
    }

    /**
     * The lines of a block at the indent of its `if`: its first line takes this indent, the blank lines at the ends go.
     * The spaces of a raw string stay, at the start and at the end of a line: they are a part of its value.
     */
    private fun blockLines(
        body: String,
        indent: String,
    ): List<String> {
        val lines = body.lines()
        val file = parse("block.kts", body)
        val starts = lines.runningFold(
            0,
        ) { start, line -> start + line.length + 1 }
        val strings = PsiTreeUtil
            .collectElementsOfType(
                file,
                KtStringTemplateExpression::class.java,
            )
            .map { it.textRange }
        val inString = { offset: Int -> strings.any { it.startOffset < offset && offset < it.endOffset } }
        // The line break after a line tells if its end is in a string.
        val ended = lines.mapIndexed { index, line -> if (inString(starts[index + 1] - 1)) line else line.trimEnd() }
        val code = lines.filterIndexed { index, line -> index > 0 && line.isNotBlank() && !inString(starts[index]) }
        val moved = code.firstOrNull().orEmpty().takeWhile { it.isWhitespace() }.length - indent.length
        val rest = ended
            .indices
            .drop(1)
            .map { index ->
                val spaces = ended[index]
                    .takeWhile { it.isWhitespace() }
                    .length
                if (inString(starts[index])) ended[index] else ended[index].drop(minOf(maxOf(moved, 0), spaces))
            }
        val first = ended
            .first()
            .trimStart()
        val all = if (first.isEmpty()) rest else listOf(indent + first) + rest
        return all
            .dropWhile { it.isBlank() }
            .dropLastWhile { it.isBlank() }
    }

    /** `if (a) { … return } else { b }` → `if (a) { … return }` / `b`, the `else` block's lines one indent out. */
    private fun dropElse(
        text: String,
        fix: Fix,
    ): String {
        val indent = text
            .substring(text.lastIndexOf('\n', fix.start - 1) + 1)
            .takeWhile { it == ' ' || it == '\t' }
        val otherwise = text.substring(fix.otherwise, fix.end)
        val block = otherwise
            .removePrefix("{")
            .removeSuffix("}")
        val lines = if (fix.isBlock) blockLines(block, indent) else listOf(indent + otherwise)
        val head = text.substring(fix.start, fix.thenEnd)
        val all = fix.comments.map { indent + it } + lines
        if (all.isEmpty()) return head
        return head + "\n" + all.joinToString("\n")
    }

    /**
     * The statement is the last one of a block whose value is used: a lambda, or a branch of an `if`, a `when` or a
     * `try`.
     */
    private fun givesValue(statement: KtExpression): Boolean {
        val block = statement.parent as? KtBlockExpression ?: return false
        if (block.statements.lastOrNull() != statement) return false
        return when (val owner = block.parent) {
            is KtCatchClause -> isUsed(owner.parent as? KtExpression)
            is KtContainerNodeForControlStructureBody -> isUsed(owner.parent as? KtIfExpression)
            is KtFunctionLiteral -> true
            is KtTryExpression -> isUsed(owner)
            is KtWhenEntry -> isUsed(owner.parent as? KtExpression)
            else -> false
        }
    }

    /**
     * The value of the expression is used: it is not a statement, or it is the last statement of a block that gives a
     * value.
     */
    private fun isUsed(expression: KtExpression?): Boolean {
        if (expression == null) return false
        return when (val parent = expression.parent) {
            is KtBlockExpression -> givesValue(expression)
            is KtContainerNodeForControlStructureBody -> isUsed(parent.parent as? KtIfExpression)
            is KtWhenEntry -> isUsed(parent.parent as? KtExpression)
            else -> true
        }
    }

    /** The branch ends with a `return`, `continue`, `break` or `throw`. */
    private fun leaves(branch: KtExpression?): Boolean {
        val last = (branch as? KtBlockExpression)
            ?.statements
            ?.lastOrNull()
            ?: branch
        return last is KtReturnExpression
            || last is KtContinueExpression
            || last is KtBreakExpression
            || last is KtThrowExpression
    }

    /** A change inside an `if`: its end in the text before the fix, and the change of length. */
    private data class Change(
        val end: Int,
        val growth: Int,
    )

    /** The offsets of an `if` to fix, in the text before the fix. */
    private class Fix(
        val comments: List<String>,
        val end: Int,
        val isBlock: Boolean,
        val otherwise: Int,
        val start: Int,
        val thenEnd: Int,
    ) {
        /** The offsets after the [changes] inside the `if`. */
        fun moved(changes: List<Change>): Fix {
            fun at(offset: Int): Int {
                return offset + changes.filter { it.end <= offset }.sumOf { it.growth }
            }
            return Fix(
                comments = comments,
                end = at(end),
                isBlock = isBlock,
                otherwise = at(otherwise),
                start = start,
                thenEnd = at(thenEnd),
            )
        }
    }
}
