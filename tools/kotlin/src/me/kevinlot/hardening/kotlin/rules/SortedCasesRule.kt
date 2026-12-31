package me.kevinlot.hardening.kotlin.rules

import java.math.BigDecimal
import me.kevinlot.hardening.kotlin.Emit
import me.kevinlot.hardening.kotlin.HardeningRule
import me.kevinlot.hardening.kotlin.RuleName
import me.kevinlot.hardening.kotlin.compareKeys
import me.kevinlot.hardening.kotlin.nameKey
import org.jetbrains.kotlin.KtNodeTypes
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.lexer.KtTokens
import org.jetbrains.kotlin.psi.KtConstantExpression
import org.jetbrains.kotlin.psi.KtDotQualifiedExpression
import org.jetbrains.kotlin.psi.KtExpression
import org.jetbrains.kotlin.psi.KtNameReferenceExpression
import org.jetbrains.kotlin.psi.KtPrefixExpression
import org.jetbrains.kotlin.psi.KtStringTemplateExpression
import org.jetbrains.kotlin.psi.KtWhenConditionWithExpression
import org.jetbrains.kotlin.psi.KtWhenEntry
import org.jetbrains.kotlin.psi.KtWhenExpression

/**
 * Checks the rule prompts-export/apply-guidelines-generated/rules/order.md: the constant cases of a `when` are in
 * order, numbers by value, then names and texts. Cases that can overlap keep their order.
 */
// hardening-rule: order
class SortedCasesRule : HardeningRule(
    ruleName = RuleName("sorted_cases"),
) {
    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        val choice = node.psi as? KtWhenExpression ?: return
        // Without a subject, each case is a condition: two can be true.
        if (choice.subjectExpression == null) return
        val entries = if (choice.entries.lastOrNull()?.isElse == true) choice.entries.dropLast(1) else choice.entries
        val keys = entries.map { firstKey(it) ?: return }
        val index = (1 until keys.size).firstOrNull { compareKeys(keys[it - 1], keys[it]) > 0 } ?: return
        val case = entries[index]
            .conditions
            .first()
        emit(
            case.textOffset,
            "The case '${case.text}' is not in order",
            false,
        )
    }

    /**
     * The key of a constant, or null for another value. A name of a constant or of an enum value starts with an
     * uppercase letter.
     */
    private fun constantKey(value: KtExpression?): List<Comparable<*>>? {
        return when (value) {
            is KtConstantExpression -> literalKey(value)
            is KtDotQualifiedExpression -> constantKey(value.selectorExpression)?.let { textKey(value.text) }
            is KtNameReferenceExpression -> textKey(value.text).takeIf { value.text.first().isUpperCase() }
            is KtPrefixExpression -> negativeKey(value)
            is KtStringTemplateExpression -> {
                val text = value
                    .entries
                    .joinToString("") { it.text }
                textKey(text).takeIf { !value.hasInterpolation() }
            }
            else -> null
        }
    }

    /** The key of the first value of [entry], or null when one of its values can overlap another case. */
    private fun firstKey(entry: KtWhenEntry): List<Comparable<*>>? {
        if (entry.guard != null) return null
        val keys = entry
            .conditions
            .map { constantKey((it as? KtWhenConditionWithExpression)?.expression) ?: return null }
        return keys.firstOrNull()
    }

    private fun integer(
        text: String,
        radix: Int,
    ): BigDecimal? {
        return text
            .drop(2)
            .trimEnd('l', 'u')
            .toBigIntegerOrNull(radix)
            ?.toBigDecimal()
    }

    private fun literalKey(literal: KtConstantExpression): List<Comparable<*>>? {
        val type = literal.node.elementType
        if (type != KtNodeTypes.INTEGER_CONSTANT && type != KtNodeTypes.FLOAT_CONSTANT) {
            return textKey(literal.text.trim('\''))
        }
        return number(literal.text)?.let { listOf(0, it) }
    }

    private fun negativeKey(value: KtPrefixExpression): List<Comparable<*>>? {
        if (value.operationToken != KtTokens.MINUS) return null
        val literal = value.baseExpression as? KtConstantExpression ?: return null
        return number(literal.text)?.let { listOf(0, it.negate()) }
    }

    /** The value of `10L`, `1_000`, `0x10`, `0b1` or `1.5f`. */
    private fun number(text: String): BigDecimal? {
        val plain = text
            .replace("_", "")
            .lowercase()
        if (plain.startsWith("0x")) return integer(plain, 16)
        if (plain.startsWith("0b")) return integer(plain, 2)
        return plain
            .trimEnd('f', 'l', 'u')
            .toBigDecimalOrNull()
    }

    private fun textKey(text: String): List<Comparable<*>> {
        return listOf<Comparable<*>>(1) + nameKey(text)
    }
}
