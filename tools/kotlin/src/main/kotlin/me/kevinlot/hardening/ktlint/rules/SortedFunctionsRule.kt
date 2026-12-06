package me.kevinlot.hardening.ktlint.rules

import com.pinterest.ktlint.rule.engine.core.api.ElementType
import com.pinterest.ktlint.rule.engine.core.api.ifAutocorrectAllowed
import me.kevinlot.hardening.ktlint.Emit
import me.kevinlot.hardening.ktlint.HardeningRule
import me.kevinlot.hardening.ktlint.canReorder
import me.kevinlot.hardening.ktlint.isExtension
import me.kevinlot.hardening.ktlint.reorder
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.lexer.KtTokens
import org.jetbrains.kotlin.psi.KtClass
import org.jetbrains.kotlin.psi.KtNamedFunction
import org.jetbrains.kotlin.psi.psiUtil.containingClass

/** The groups of functions, in their order. The public group also has `open`, `override` and `internal`. */
private val GROUPS = listOf("abstract", "public", "protected", "private")

/** The order of the groups, for the messages. */
private val ORDER = GROUPS.joinToString(", ")

/**
 * Checks the rule rules/order.md for the functions of a file and of a class: in the order of [GROUPS], each group by name.
 * The extensions are apart: see [DeclarationOrderRule]. The fix moves each function with its doc and its comment lines.
 */
class SortedFunctionsRule : HardeningRule(id = "hardening:sorted-functions") {
    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        if (node.elementType != ElementType.FILE && node.elementType != ElementType.CLASS_BODY) return
        val functions = node.getChildren(null).filter { it.elementType == ElementType.FUN && !isExtension(it) }
        if (functions.size < 2) return
        val sorted = functions.sortedWith(compareBy({ GROUPS.indexOf(group(it)) }, { name(it) }))
        val first = functions.indices.firstOrNull { functions[it] != sorted[it] } ?: return
        val function = functions[first]
        val offset = (function.psi as? KtNamedFunction)?.nameIdentifier?.textOffset ?: function.startOffset
        emit(offset, "The function '${name(function)}' is not in order: $ORDER, each by name", canReorder(functions))
            .ifAutocorrectAllowed { reorder(node, functions, sorted) }
    }

    /** The group of [function]. A function of an interface without a body is abstract. */
    private fun group(function: ASTNode): String {
        val psi = function.psi as? KtNamedFunction ?: return "public"
        val inInterface = (psi.containingClass() as? KtClass)?.isInterface() == true
        if (psi.hasModifier(KtTokens.ABSTRACT_KEYWORD) || (inInterface && !psi.hasBody())) return "abstract"
        if (psi.hasModifier(KtTokens.PROTECTED_KEYWORD)) return "protected"
        if (psi.hasModifier(KtTokens.PRIVATE_KEYWORD)) return "private"
        return "public"
    }

    private fun name(function: ASTNode): String = (function.psi as? KtNamedFunction)?.name.orEmpty()
}
