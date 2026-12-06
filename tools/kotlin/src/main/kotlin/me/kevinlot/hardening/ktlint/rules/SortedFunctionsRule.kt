package me.kevinlot.hardening.ktlint.rules

import com.pinterest.ktlint.rule.engine.core.api.ElementType
import com.pinterest.ktlint.rule.engine.core.api.ifAutocorrectAllowed
import me.kevinlot.hardening.ktlint.Emit
import me.kevinlot.hardening.ktlint.HardeningRule
import me.kevinlot.hardening.ktlint.leadingComments
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.com.intellij.psi.PsiComment
import org.jetbrains.kotlin.com.intellij.psi.PsiWhiteSpace
import org.jetbrains.kotlin.lexer.KtTokens
import org.jetbrains.kotlin.psi.KtClass
import org.jetbrains.kotlin.psi.KtNamedFunction
import org.jetbrains.kotlin.psi.psiUtil.containingClass

/** The groups of functions, in their order: the contract of the class first, then from the most open to the most closed. */
private val GROUPS = listOf("abstract", "override", "public", "internal", "protected", "private")

/** The order of the groups, for the messages. */
private val ORDER = GROUPS.joinToString(", ")

/** The visibilities with a group of their own. */
private val VISIBILITIES = listOf(KtTokens.INTERNAL_KEYWORD, KtTokens.PRIVATE_KEYWORD, KtTokens.PROTECTED_KEYWORD)

/**
 * Checks the rule rules/order.md for the functions of a file and of a class: in the order of [GROUPS], each group by name.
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
        val sorted = functions.sortedWith(compareBy({ GROUPS.indexOf(group(it)) }, { name(it) }))
        val first = functions.indices.firstOrNull { functions[it] != sorted[it] } ?: return
        val function = functions[first]
        val offset = (function.psi as? KtNamedFunction)?.nameIdentifier?.textOffset ?: function.startOffset
        emit(offset, "The function '${name(function)}' is not in order: $ORDER, each by name", fixable(functions))
            .ifAutocorrectAllowed { sort(node, functions, sorted) }
    }

    /** No comment apart from a function, like a section title: the fix would leave it in its place. */
    private fun fixable(functions: List<ASTNode>): Boolean {
        return functions.none { function ->
            val first = leadingComments(function).firstOrNull() ?: function
            var previous = first.treePrev
            while (previous?.psi is PsiWhiteSpace) previous = previous.treePrev
            previous?.psi is PsiComment
        }
    }

    /** The group of [function]. A function of an interface without a body is abstract. */
    private fun group(function: ASTNode): String {
        val psi = function.psi as? KtNamedFunction ?: return "public"
        val inInterface = (psi.containingClass() as? KtClass)?.isInterface() == true
        if (psi.hasModifier(KtTokens.ABSTRACT_KEYWORD) || (inInterface && !psi.hasBody())) return "abstract"
        if (psi.hasModifier(KtTokens.OVERRIDE_KEYWORD)) return "override"
        return VISIBILITIES.firstOrNull { psi.hasModifier(it) }?.value ?: "public"
    }

    private fun name(function: ASTNode): String = (function.psi as? KtNamedFunction)?.name.orEmpty()

    /** Puts a copy of each sorted function, with its comment lines, in the place of the function at its index. */
    private fun sort(
        parent: ASTNode,
        functions: List<ASTNode>,
        sorted: List<ASTNode>,
    ) {
        val leadings = functions.associateWith { leadingComments(it) }
        val copies = sorted.map { function -> leadings.getValue(function).map { it.clone() as ASTNode } to function.clone() as ASTNode }
        functions.forEachIndexed { index, function ->
            leadings.getValue(function).forEach { parent.removeChild(it) }
            val (comments, copy) = copies[index]
            comments.forEach { parent.addChild(it, function) }
            parent.replaceChild(function, copy)
        }
    }
}
