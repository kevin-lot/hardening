package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.ElementType
import me.kevinlot.hardening.kotlin.Emit
import me.kevinlot.hardening.kotlin.HardeningRule
import me.kevinlot.hardening.kotlin.RuleName
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.lexer.KtTokens
import org.jetbrains.kotlin.psi.KtNamedFunction

/**
 * Checks the rule prompts-export/apply-guidelines-generated/rules/no-infix.md: no `infix` function, because one more
 * parameter changes each call. A call of an `infix` function of a library stays possible.
 */
// hardening-rule: no-infix
class NoInfixDeclarationRule : HardeningRule(
    ruleName = RuleName("no_infix_declaration"),
) {
    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        if (node.elementType != ElementType.FUN) return
        val function = node.psi as? KtNamedFunction ?: return
        val infix = function
            .modifierList
            ?.getModifier(KtTokens.INFIX_KEYWORD)
            ?: return
        emit(
            infix.textOffset,
            "No `infix` function: write a plain function, called as `a.f(b)`",
            false,
        )
    }
}
