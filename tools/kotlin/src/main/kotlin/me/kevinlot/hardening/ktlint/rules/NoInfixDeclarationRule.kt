package me.kevinlot.hardening.ktlint.rules

import com.pinterest.ktlint.rule.engine.core.api.ElementType
import me.kevinlot.hardening.ktlint.Emit
import me.kevinlot.hardening.ktlint.HardeningRule
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.lexer.KtTokens
import org.jetbrains.kotlin.psi.KtNamedFunction

/**
 * Checks the rule prompts/apply-guidelines/rules/no-infix.md: no `infix` function, because one more parameter changes each call.
 * A call of an `infix` function of a library stays possible.
 */
class NoInfixDeclarationRule : HardeningRule(id = "hardening:no-infix-declaration") {
    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        if (node.elementType != ElementType.FUN) return
        val function = node.psi as? KtNamedFunction ?: return
        val infix = function.modifierList?.getModifier(KtTokens.INFIX_KEYWORD) ?: return
        emit(infix.textOffset, "No `infix` function: write a plain function, called as `a.f(b)`", false)
    }
}
