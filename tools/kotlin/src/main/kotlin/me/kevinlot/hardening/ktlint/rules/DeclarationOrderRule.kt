package me.kevinlot.hardening.ktlint.rules

import com.pinterest.ktlint.rule.engine.core.api.ElementType
import com.pinterest.ktlint.rule.engine.core.api.ifAutocorrectAllowed
import me.kevinlot.hardening.ktlint.Emit
import me.kevinlot.hardening.ktlint.HardeningRule
import me.kevinlot.hardening.ktlint.canReorder
import me.kevinlot.hardening.ktlint.isExtension
import me.kevinlot.hardening.ktlint.reorder
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.psi.KtDeclaration
import org.jetbrains.kotlin.psi.KtNamedDeclaration
import org.jetbrains.kotlin.psi.KtNamedFunction
import org.jetbrains.kotlin.psi.KtObjectDeclaration

/** The kinds of a class body, in their order. */
private val CLASS_KINDS = listOf("companion object", "properties", "constructors", "functions", "classes", "extensions")

/** The kinds of a file, in their order. */
private val FILE_KINDS = listOf("properties", "type aliases", "functions", "classes", "extensions")

/** The kinds whose items keep their order: it is the order of the initialization, or [SortedFunctionsRule] sorts them. */
private val KEPT = setOf("constructors", "functions", "properties")

/**
 * Checks the rule rules/order.md for the kinds of declarations, in a file ([FILE_KINDS]) and in a class ([CLASS_KINDS]).
 * Classes and type aliases are sorted by name, extensions by type and then by name.
 */
class DeclarationOrderRule : HardeningRule(id = "hardening:declaration-order") {
    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        val kinds =
            when (node.elementType) {
                ElementType.FILE -> FILE_KINDS
                ElementType.CLASS_BODY -> CLASS_KINDS
                else -> return
            }
        val items = node.getChildren(null).filter { it.psi is KtDeclaration && it.elementType != ElementType.ENUM_ENTRY }
        val sorted = items.sortedWith(compareBy({ kinds.indexOf(kind(it)) }, { key(it) }))
        val first = items.indices.firstOrNull { items[it] != sorted[it] } ?: return
        val item = items[first]
        val offset = (item.psi as? KtNamedDeclaration)?.nameIdentifier?.textOffset ?: item.startOffset
        val order = kinds.joinToString(", ")
        emit(offset, "The declaration '${name(item)}' is not in its place: $order", canReorder(items))
            .ifAutocorrectAllowed { reorder(node, items, sorted) }
    }

    /** What sorts [item] in its kind: nothing for a kept kind, its type and name for an extension, else its name. */
    private fun key(item: ASTNode): String {
        val kind = kind(item)
        if (kind in KEPT || kind == "companion object") return ""
        if (kind == "extensions") return "${(item.psi as KtNamedFunction).receiverTypeReference?.text} ${name(item)}"
        return name(item)
    }

    private fun kind(item: ASTNode): String = when (item.elementType) {
        ElementType.CLASS -> "classes"
        ElementType.FUN -> if (isExtension(item)) "extensions" else "functions"
        ElementType.OBJECT_DECLARATION -> if ((item.psi as KtObjectDeclaration).isCompanion()) "companion object" else "classes"
        ElementType.SECONDARY_CONSTRUCTOR -> "constructors"
        ElementType.TYPEALIAS -> "type aliases"
        else -> "properties"
    }

    private fun name(item: ASTNode): String = (item.psi as? KtNamedDeclaration)?.name.orEmpty()
}
