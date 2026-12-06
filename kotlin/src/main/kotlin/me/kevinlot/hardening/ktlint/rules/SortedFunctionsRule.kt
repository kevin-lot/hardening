package me.kevinlot.hardening.ktlint.rules

import com.pinterest.ktlint.rule.engine.core.api.ElementType
import com.pinterest.ktlint.rule.engine.core.api.ifAutocorrectAllowed
import me.kevinlot.hardening.ktlint.Emit
import me.kevinlot.hardening.ktlint.HardeningRule
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.com.intellij.psi.PsiComment
import org.jetbrains.kotlin.com.intellij.psi.PsiWhiteSpace
import org.jetbrains.kotlin.lexer.KtTokens
import org.jetbrains.kotlin.psi.KtNamedFunction

/**
 * Checks the rule "Order" of ~/Documents/dev/CLAUDE.md for the functions of a file and of a class: the public ones,
 * then the private ones, each group by name. The fix moves each function with its doc and annotations.
 */
class SortedFunctionsRule : HardeningRule(id = "hardening:sorted-functions") {
    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        if (node.elementType != ElementType.FILE && node.elementType != ElementType.CLASS_BODY) return
        val functions = node.getChildren(null).filter { it.elementType == ElementType.FUN }
        if (functions.size < 2) return
        val sorted = functions.sortedWith(compareBy({ isPrivate(it) }, { name(it) }))
        val first = functions.indices.firstOrNull { functions[it] != sorted[it] } ?: return
        val function = functions[first]
        val offset = (function.psi as? KtNamedFunction)?.nameIdentifier?.textOffset ?: function.startOffset
        emit(offset, "The function '${name(function)}' is not in order: public, then private, each by name", fixable(functions))
            .ifAutocorrectAllowed { sort(node, functions, sorted) }
    }

    /** No comment just before a function: it would stay in its place. */
    private fun fixable(functions: List<ASTNode>): Boolean {
        return functions.none { function ->
            var previous = function.treePrev
            while (previous?.psi is PsiWhiteSpace) previous = previous.treePrev
            previous?.psi is PsiComment
        }
    }

    private fun isPrivate(function: ASTNode): Boolean = (function.psi as? KtNamedFunction)?.hasModifier(KtTokens.PRIVATE_KEYWORD) == true

    private fun name(function: ASTNode): String = (function.psi as? KtNamedFunction)?.name.orEmpty()

    /** Puts a copy of each sorted function in the place of the function at its index. */
    private fun sort(
        parent: ASTNode,
        functions: List<ASTNode>,
        sorted: List<ASTNode>,
    ) {
        val copies = sorted.map { it.clone() as ASTNode }
        functions.forEachIndexed { index, function -> parent.replaceChild(function, copies[index]) }
    }
}
