package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.Emit
import me.kevinlot.hardening.kotlin.HardeningRule
import me.kevinlot.hardening.kotlin.RuleName
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.psi.KtCallExpression
import org.jetbrains.kotlin.psi.KtThrowExpression

private const val MESSAGE = "the caller cannot see this failure: return an `Outcome`, or write `error()` or `check()` for a bug"

/** The calls that throw later: in a `CompletableFuture`, and in a coroutine. */
private val CALLS = setOf(
    "completeExceptionally",
    "resumeWithException",
)

/**
 * Checks the rule prompts-export/apply-guidelines-generated/rules/typed-errors.md: the code throws nothing. A test can
 * throw what a library throws.
 */
// hardening-rule: typed-errors
class NoThrowRule : HardeningRule(
    ruleName = RuleName("no_throw"),
) {
    override val readsTests = false

    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        val element = node.psi
        if (element is KtThrowExpression) emit(
            node.startOffset,
            "`throw`: $MESSAGE",
            false,
        )
        val callee = (element as? KtCallExpression)?.calleeExpression ?: return
        if (callee.text in CALLS) emit(
            callee.textOffset,
            "`${callee.text}`: $MESSAGE",
            false,
        )
    }
}
