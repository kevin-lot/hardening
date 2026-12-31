package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.Emit
import me.kevinlot.hardening.kotlin.HardeningRule
import me.kevinlot.hardening.kotlin.RuleName
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.com.intellij.psi.PsiElement
import org.jetbrains.kotlin.lexer.KtTokens
import org.jetbrains.kotlin.psi.KtBinaryExpression
import org.jetbrains.kotlin.psi.KtBlockExpression
import org.jetbrains.kotlin.psi.KtCallExpression
import org.jetbrains.kotlin.psi.KtDeclaration
import org.jetbrains.kotlin.psi.KtDotQualifiedExpression
import org.jetbrains.kotlin.psi.KtExpression
import org.jetbrains.kotlin.psi.KtIfExpression
import org.jetbrains.kotlin.psi.KtNamedFunction
import org.jetbrains.kotlin.psi.KtParameter
import org.jetbrains.kotlin.psi.KtParenthesizedExpression
import org.jetbrains.kotlin.psi.KtProperty
import org.jetbrains.kotlin.psi.KtTryExpression
import org.jetbrains.kotlin.psi.KtUserType
import org.jetbrains.kotlin.psi.KtWhenExpression

/**
 * Checks the rule prompts-export/apply-guidelines-generated/rules/no-tuple.md: no `Pair` or `Triple`, and no function
 * or property that gives an `a to b`. The names of the fields, `first` and `second`, need the types: the review.
 */
// hardening-rule: no-tuple
class NoTupleRule : HardeningRule(
    ruleName = RuleName("no_tuple"),
) {
    private companion object {
        const val MESSAGE = "a group of values without a name: write a data class with a name for each field"
        val TUPLES = setOf("Pair", "Triple")
    }

    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        val element = node.psi
        val name = when (element) {
            is KtCallExpression -> element.calleeExpression?.text
            is KtUserType -> element.referencedName
            else -> null
        }
        if (name in TUPLES && !isOverridden(element)) emit(
            node.startOffset,
            "`$name`: $MESSAGE",
            false,
        )
        val to = givenTo(undeclaredValue(element)) ?: return
        emit(to.textOffset, "`to`: $MESSAGE", false)
    }

    /** The first `to` that gives [value]: directly, or in a branch. */
    private fun givenTo(value: KtExpression?): KtExpression? {
        return when (value) {
            is KtBinaryExpression -> givenToOfOperator(value)
            is KtBlockExpression -> givenTo(value.statements.lastOrNull())
            is KtDotQualifiedExpression -> {
                val call = value.selectorExpression as? KtCallExpression
                call
                    ?.calleeExpression
                    ?.takeIf { it.text == "to" }
            }
            is KtIfExpression -> givenTo(value.then) ?: givenTo(value.`else`)
            is KtParenthesizedExpression -> givenTo(value.expression)
            is KtTryExpression -> {
                givenTo(value.tryBlock) ?: value.catchClauses.firstNotNullOfOrNull { givenTo(it.catchBody) }
            }
            is KtWhenExpression -> value.entries.firstNotNullOfOrNull { givenTo(it.expression) }
            else -> null
        }
    }

    private fun givenToOfOperator(value: KtBinaryExpression): KtExpression? {
        return when (value.operationReference.text) {
            "?:" -> givenTo(value.left) ?: givenTo(value.right)
            "to" -> value.operationReference
            else -> null
        }
    }

    /** Whether [element] is in the signature of an `override`: the overridden declaration chooses its types. */
    private fun isOverridden(element: PsiElement): Boolean {
        var parent = element.parent
        while (parent != null) {
            if (parent is KtDeclaration && parent.hasModifier(KtTokens.OVERRIDE_KEYWORD)) return true
            if (parent is KtExpression && parent !is KtParameter) return false
            parent = parent.parent
        }
        return false
    }

    /**
     * The value that gives its type to [element]: a function, or a property that is not local, without a written type
     * or an `override`.
     */
    private fun undeclaredValue(element: PsiElement): KtExpression? {
        if (element is KtDeclaration && element.hasModifier(KtTokens.OVERRIDE_KEYWORD)) return null
        if (element is KtNamedFunction && element.typeReference == null && !element.hasBlockBody()) {
            return element.bodyExpression
        }
        if (element !is KtProperty || element.isLocal || element.typeReference != null) return null
        return element.initializer ?: element.getter?.bodyExpression
    }
}
