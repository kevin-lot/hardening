package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.Emit
import me.kevinlot.hardening.kotlin.HardeningRule
import me.kevinlot.hardening.kotlin.RuleName
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.psi.KtFunctionType
import org.jetbrains.kotlin.psi.KtNullableType
import org.jetbrains.kotlin.psi.KtTypeAlias

/**
 * Checks the rule prompts-export/apply-guidelines-generated/rules/aliases.md: a `typealias` names only a function type.
 * For the compiler, the alias of another type is that type.
 */
// hardening-rule: aliases
class AliasOnlyForFunctionRule : HardeningRule(
    ruleName = RuleName("alias_only_for_function"),
) {
    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        val alias = node.psi as? KtTypeAlias ?: return
        val type = alias
            .getTypeReference()
            ?.typeElement
        // `((Int) -> Unit)?` is a function type too.
        val named = if (type is KtNullableType) type.innerType else type
        if (named is KtFunctionType) return
        val offset = alias.nameIdentifier?.textOffset ?: node.startOffset
        emit(
            offset,
            "The typealias '${alias.name}' does not name a function type: write a value class, or the type itself",
            false,
        )
    }
}
