package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.Emit
import me.kevinlot.hardening.kotlin.HardeningRule
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.psi.KtThrowExpression

private const val MESSAGE = "`throw`: the caller cannot see this failure: return an `Outcome`, or write `error()` or `check()` for a bug"

/**
 * Checks the rule prompts-export/apply-guidelines-generated/rules/typed-errors.md: the code throws nothing. A test can throw what a library
 * throws.
 */
// hardening-rule: typed-errors
class NoThrowRule : HardeningRule(
    id = "hardening:no-throw",
) {
    override val readsTests = false

    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        if (node.psi is KtThrowExpression) emit(node.startOffset, MESSAGE, false)
    }
}
