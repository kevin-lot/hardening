package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.Emit
import me.kevinlot.hardening.kotlin.HardeningRule
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.lexer.KtTokens

private const val MESSAGE = "`!!` forces a value that can be null: write `?: return`, a `when`, or `?: error(…)` with the reason"

/** Checks the rule prompts-export/apply-guidelines-generated/rules/no-forced-value.md: no `!!`, also in the tests. */
// hardening-rule: no-forced-value
class NoForcedValueRule : HardeningRule(
    id = "hardening:no-forced-value",
) {
    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        if (node.elementType == KtTokens.EXCLEXCL) emit(node.startOffset, MESSAGE, false)
    }
}
