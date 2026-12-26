package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.Emit
import me.kevinlot.hardening.kotlin.HardeningRule
import me.kevinlot.hardening.kotlin.RuleName
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.psi.KtDotQualifiedExpression
import org.jetbrains.kotlin.psi.KtUserType

private const val MESSAGE = "`Result`: its failure is any `Throwable`: write the `Outcome` of the project"

/** The functions that make a `kotlin.Result`. */
private val FACTORIES = setOf("failure", "success")

/**
 * Checks the rule prompts-export/apply-guidelines-generated/rules/typed-errors.md: no `kotlin.Result`. It has one type argument: a `Result`
 * of a library with none or two is another type.
 */
// hardening-rule: typed-errors
class NoKotlinResultRule : HardeningRule(
    ruleName = RuleName("no_kotlin_result"),
) {
    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        if (isKotlinResult(node)) emit(node.startOffset, MESSAGE, false)
    }

    private fun isKotlinResult(node: ASTNode): Boolean {
        return when (val element = node.psi) {
            is KtDotQualifiedExpression -> {
                val function = element.selectorExpression?.firstChild?.text
                element.receiverExpression.text in setOf("Result", "kotlin.Result") && function in FACTORIES
            }
            is KtUserType -> {
                val isKotlin = element.qualifier?.text in setOf(null, "kotlin")
                isKotlin && element.referencedName == "Result" && element.typeArguments.size == 1
            }
            else -> false
        }
    }
}
