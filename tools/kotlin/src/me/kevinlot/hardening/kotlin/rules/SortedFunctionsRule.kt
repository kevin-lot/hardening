package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.ElementType
import me.kevinlot.hardening.kotlin.Emit
import me.kevinlot.hardening.kotlin.HardeningRule
import me.kevinlot.hardening.kotlin.RuleName
import me.kevinlot.hardening.kotlin.canReorder
import me.kevinlot.hardening.kotlin.compareKeys
import me.kevinlot.hardening.kotlin.ifAutocorrectAllowed
import me.kevinlot.hardening.kotlin.isExtension
import me.kevinlot.hardening.kotlin.nameKey
import me.kevinlot.hardening.kotlin.parametersKey
import me.kevinlot.hardening.kotlin.reorder
import me.kevinlot.hardening.kotlin.visibilityRank
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.lexer.KtTokens
import org.jetbrains.kotlin.psi.KtNamedFunction
import org.jetbrains.kotlin.psi.psiUtil.containingClass

/** The groups of functions, in their order. The public group also has `open` and `override`. */
private val GROUPS = listOf(
    "abstract",
    "public",
    "internal",
    "protected",
    "private",
)

/** The order of the groups, for the messages. */
private val ORDER = GROUPS.joinToString(", ")

/**
 * Checks the rule prompts-export/apply-guidelines-generated/rules/order-kotlin.md for the functions: in the order of
 * [GROUPS], each group by name. [DeclarationOrderRule] orders the extensions of a file.
 */
// hardening-rule: order-kotlin
class SortedFunctionsRule : HardeningRule(
    ruleName = RuleName("sorted_functions"),
) {
    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        if (node.elementType != ElementType.FILE && node.elementType != ElementType.CLASS_BODY) return
        // The extensions of a class come after its functions. Those of a file are for DeclarationOrderRule.
        val inClass = node.elementType == ElementType.CLASS_BODY
        val functions = node
            .getChildren(null)
            .filter { it.elementType == ElementType.FUN && (inClass || !isExtension(it)) }
        if (functions.size < 2) return
        val sorted = functions.sortedWith { a, b -> compareKeys(key(a), key(b)) }
        val first = functions
            .indices
            .firstOrNull { functions[it] != sorted[it] }
            ?: return
        val function = functions[first]
        val offset = (function.psi as? KtNamedFunction)?.nameIdentifier?.textOffset ?: function.startOffset
        val message = "The function '${name(function)}' is not in order: $ORDER, each by name"
        emit(offset, message, canReorder(functions)).ifAutocorrectAllowed { reorder(node, functions, sorted) }
    }

    /** The group of [function]. A function of an interface without a body is abstract. */
    private fun group(function: ASTNode): String {
        val psi = function.psi as? KtNamedFunction ?: return "public"
        val inInterface = psi.containingClass()?.isInterface() == true
        if (psi.hasModifier(KtTokens.ABSTRACT_KEYWORD) || (inInterface && !psi.hasBody())) return "abstract"
        return GROUPS[visibilityRank(psi) + 1]
    }

    /**
     * The functions before the extensions, the group, the name without case, then the parameters: they order the
     * overloads.
     */
    private fun key(function: ASTNode): List<Comparable<*>> {
        val parameters = parametersKey((function.psi as? KtNamedFunction)?.valueParameterList)
        val group = listOf(
            if (isExtension(function)) 1 else 0,
            GROUPS.indexOf(group(function)),
        )
        return group + nameKey(name(function)) + listOf(parameters.lowercase(), parameters)
    }

    private fun name(function: ASTNode): String {
        return (function.psi as? KtNamedFunction)
            ?.name
            .orEmpty()
    }
}
