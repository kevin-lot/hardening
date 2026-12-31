package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.Emit
import me.kevinlot.hardening.kotlin.HardeningRule
import me.kevinlot.hardening.kotlin.RuleName
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.lexer.KtTokens
import org.jetbrains.kotlin.psi.KtCallExpression
import org.jetbrains.kotlin.psi.KtCallableReferenceExpression

private const val MESSAGE = "forces a value that can be null: write `?: return`, a `when`, or `?: error(…)` with the reason"

/** The functions that do the same as `!!`. */
private val FUNCTIONS = setOf("checkNotNull", "requireNotNull")

/**
 * Checks the rule prompts-export/apply-guidelines-generated/rules/no-forced-value.md: no `!!` and no function that does
 * the same, also in the tests.
 */
// hardening-rule: no-forced-value
class NoForcedValueRule : HardeningRule(
    ruleName = RuleName("no_forced_value"),
) {
    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        if (node.elementType == KtTokens.EXCLEXCL) emit(node.startOffset, "`!!` $MESSAGE", false)
        val function = when (val element = node.psi) {
            is KtCallExpression -> element.calleeExpression
            is KtCallableReferenceExpression -> element.callableReference
            else -> null
        } ?: return
        if (function.text in FUNCTIONS) emit(
            function.textOffset,
            "`${function.text}` $MESSAGE",
            false,
        )
    }
}
