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
 * Checks the rule rules/order.md for the functions of a file and of a class: public, then private, each group by name.
 * The fix moves each function with its doc, its annotations and the comment lines just above it.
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

    /** No comment apart from a function, like a section title: the fix would leave it in its place. */
    private fun fixable(functions: List<ASTNode>): Boolean {
        return functions.none { function ->
            val first = leading(function).firstOrNull() ?: function
            var previous = first.treePrev
            while (previous?.psi is PsiWhiteSpace) previous = previous.treePrev
            previous?.psi is PsiComment
        }
    }

    private fun isPrivate(function: ASTNode): Boolean = (function.psi as? KtNamedFunction)?.hasModifier(KtTokens.PRIVATE_KEYWORD) == true

    /**
     * The comment lines just above [function], with the whitespace between them: no blank line, and
     * no code before them on their line.
     */
    private fun leading(function: ASTNode): List<ASTNode> {
        val nodes = mutableListOf<ASTNode>()
        var whitespace = function.treePrev
        while (whitespace?.psi is PsiWhiteSpace && whitespace.text.count { it == '\n' } == 1) {
            val comment = whitespace.treePrev
            if (comment?.psi !is PsiComment) break
            val before = comment.treePrev
            if (before != null && (before.psi !is PsiWhiteSpace || '\n' !in before.text)) break
            nodes.add(0, whitespace)
            nodes.add(0, comment)
            whitespace = before
        }
        return nodes
    }

    private fun name(function: ASTNode): String = (function.psi as? KtNamedFunction)?.name.orEmpty()

    /** Puts a copy of each sorted function, with its comment lines, in the place of the function at its index. */
    private fun sort(
        parent: ASTNode,
        functions: List<ASTNode>,
        sorted: List<ASTNode>,
    ) {
        val leadings = functions.associateWith { leading(it) }
        val copies = sorted.map { function -> leadings.getValue(function).map { it.clone() as ASTNode } to function.clone() as ASTNode }
        functions.forEachIndexed { index, function ->
            leadings.getValue(function).forEach { parent.removeChild(it) }
            val (comments, copy) = copies[index]
            comments.forEach { parent.addChild(it, function) }
            parent.replaceChild(function, copy)
        }
    }
}
