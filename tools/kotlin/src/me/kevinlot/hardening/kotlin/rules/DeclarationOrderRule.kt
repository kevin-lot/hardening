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
import org.jetbrains.kotlin.com.intellij.psi.util.PsiTreeUtil
import org.jetbrains.kotlin.lexer.KtTokens
import org.jetbrains.kotlin.psi.KtCallableDeclaration
import org.jetbrains.kotlin.psi.KtClass
import org.jetbrains.kotlin.psi.KtClassOrObject
import org.jetbrains.kotlin.psi.KtDeclaration
import org.jetbrains.kotlin.psi.KtNameReferenceExpression
import org.jetbrains.kotlin.psi.KtNamedDeclaration
import org.jetbrains.kotlin.psi.KtNamedFunction
import org.jetbrains.kotlin.psi.KtObjectDeclaration
import org.jetbrains.kotlin.psi.KtProperty
import org.jetbrains.kotlin.psi.KtSecondaryConstructor
import org.jetbrains.kotlin.psi.KtTypeAlias
import org.jetbrains.kotlin.psi.psiUtil.containingClass

/** The order of a class body, for the messages. */
private const val CLASS_ORDER = "companion object, constructors, properties, functions, extensions, classes"

/** The order of a file, for the messages. */
private const val FILE_ORDER = "type aliases, value classes, properties, classes with their extensions, other extensions, functions"

/**
 * Checks the rule prompts-export/apply-guidelines-generated/rules/order-kotlin.md for the declarations of a file and of
 * a class. The functions keep their order here: [SortedFunctionsRule] sorts them.
 */
// hardening-rule: order-kotlin
class DeclarationOrderRule : HardeningRule(
    ruleName = RuleName("declaration_order"),
) {
    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        val inFile = node.elementType == ElementType.FILE
        if (!inFile && node.elementType != ElementType.CLASS_BODY) return
        val items = node
            .getChildren(null)
            .filter { it.psi is KtDeclaration && it.elementType != ElementType.ENUM_ENTRY }
        val classes = items
            .mapNotNull { it.psi as? KtClassOrObject }
            .associateBy { it.name.orEmpty() }
        val keys = items.associateWith { if (inFile) fileKey(it, classes) else classKey(it) }
        val sorted = constantsFirstUsed(items.sortedWith { a, b -> compareKeys(keys.getValue(a), keys.getValue(b)) })
        val first = items
            .indices
            .firstOrNull { items[it] != sorted[it] }
            ?: return
        val item = items[first]
        val offset = (item.psi as? KtNamedDeclaration)?.nameIdentifier?.textOffset ?: item.startOffset
        val order = if (inFile) FILE_ORDER else CLASS_ORDER
        val message = "The declaration '${name(item)}' is not in its place: $order"
        emit(offset, message, canReorder(items)).ifAutocorrectAllowed {
            reorder(
                node,
                items,
                sorted,
            ) { keys.getValue(it).take(2) }
        }
    }

    /** The key of [item] in a class body. */
    private fun classKey(item: ASTNode): List<Comparable<*>> {
        val psi = item.psi
        // Kotlin initializes the companion before the first object of the class: its place in the text changes nothing.
        if ((psi as? KtObjectDeclaration)?.isCompanion() == true) return listOf(0)
        if (psi is KtSecondaryConstructor) return listOf(
            1,
            parametersKey(psi.valueParameterList).lowercase(),
        )
        if (isExtension(item)) return listOf(4)
        if (psi is KtNamedFunction) return listOf(3)
        if (psi is KtClassOrObject) return listOf(5) + typeKey(psi)
        return listOf(2) + propertyKey(item)
    }

    /**
     * Moves each `const` after the `const` that it reads, because Kotlin needs them in this order. The other `const`
     * keep their order by name.
     */
    private fun constantsFirstUsed(sorted: List<ASTNode>): List<ASTNode> {
        val constants = sorted.filter { (it.psi as? KtProperty)?.hasModifier(KtTokens.CONST_KEYWORD) == true }
        val names = constants.associateBy { (it.psi as KtProperty).name.orEmpty() }
        val reads = constants.associateWith { constant ->
            val initializer = (constant.psi as KtProperty).initializer
            val used = PsiTreeUtil.collectElementsOfType(
                initializer,
                KtNameReferenceExpression::class.java,
            )
            used
                .mapNotNull { names[it.getReferencedName()] }
                .filter { it != constant }
                .toSet()
        }
        val ordered = mutableListOf<ASTNode>()
        val waiting = constants.toMutableList()
        while (waiting.isNotEmpty()) {
            val next = waiting.firstOrNull { constant -> reads.getValue(constant).all { it in ordered } }
                ?: waiting.first()
            ordered.add(next)
            waiting.remove(next)
        }
        val queue = ordered.iterator()
        return sorted.map { if (it in names.values) queue.next() else it }
    }

    /** The parts of a key for an extension: its type, `val` before `fun`, then its name. */
    private fun extensionKey(extension: KtCallableDeclaration): List<Comparable<*>> {
        val type = extension
            .receiverTypeReference
            ?.text
            .orEmpty()
        return nameKey(type) + listOf(if (extension is KtProperty) 0 else 1) + nameKey(extension.name.orEmpty())
    }

    /** The key of [item] in a file. An extension of a class of the file comes just after that class. */
    private fun fileKey(
        item: ASTNode,
        classes: Map<String, KtClassOrObject>,
    ): List<Comparable<*>> {
        val psi = item.psi
        if (psi is KtTypeAlias) return listOf(0, visibilityRank(psi)) + nameKey(psi.name.orEmpty())
        if (psi is KtCallableDeclaration && psi.receiverTypeReference != null) {
            val type = psi
                .receiverTypeReference
                ?.text
                .orEmpty()
            val owner = classes[type.removeSuffix("?")] ?: return listOf(4) + extensionKey(psi)
            val kind = if (psi is KtProperty) 0 else 1
            return (
                listOf(place(owner))
                + typeKey(owner)
                + listOf(1, kind)
                + nameKey(psi.name.orEmpty())
                + listOf(type.length)
            )
        }
        if (psi is KtNamedFunction) return listOf(5)
        if (psi is KtClassOrObject) return listOf(place(psi)) + typeKey(psi) + listOf(0)
        return listOf(2) + propertyKey(item)
    }

    private fun isValue(type: KtClassOrObject): Boolean {
        return type.hasModifier(KtTokens.VALUE_KEYWORD) || type.hasModifier(KtTokens.INLINE_KEYWORD)
    }

    /** The kind of [type], in the order of the decision. */
    private fun kindRank(type: KtClassOrObject): Int {
        if (type !is KtClass) return 10
        val sealed = type.hasModifier(KtTokens.SEALED_KEYWORD)
        if (isValue(type)) return 0
        if (type.isInterface()) return if (sealed) 1 else 3
        val ranks = listOf(
            sealed to 2,
            type.hasModifier(KtTokens.ABSTRACT_KEYWORD) to 4,
            type.hasModifier(KtTokens.OPEN_KEYWORD) to 5,
            type.isEnum() to 6,
            type.isAnnotation() to 7,
            type.isData() to 8,
        )
        return ranks
            .firstOrNull { it.first }
            ?.second
            ?: 9
    }

    private fun name(item: ASTNode): String {
        val psi = item.psi
        // Their names are those of the class and of `Companion`: the message names the declaration.
        if (psi is KtSecondaryConstructor) return "constructor"
        if ((psi as? KtObjectDeclaration)?.isCompanion() == true) return "companion object"
        return (psi as? KtNamedDeclaration)?.name ?: item.text.substringBefore('\n').take(40)
    }

    /** The place of [type] in a file: a value class names a value, so it is next to the type aliases. */
    private fun place(type: KtClassOrObject): Int {
        return if (isValue(type)) 1 else 3
    }

    /**
     * The parts of a key for a property: `const`, `lateinit`, then the properties with an initializer and the `init`
     * blocks in their order, then the others by group and name.
     */
    private fun propertyKey(item: ASTNode): List<Comparable<*>> {
        val property = item.psi as? KtProperty ?: return listOf(2)
        val name = nameKey(property.name.orEmpty())
        if (property.hasModifier(KtTokens.CONST_KEYWORD)) return listOf(0) + name
        if (property.hasModifier(KtTokens.LATEINIT_KEYWORD)) return listOf(1) + name
        if (property.hasInitializer() || property.hasDelegate()) return listOf(2)
        val inInterface = property.containingClass()?.isInterface() == true
        val abstract = property.hasModifier(KtTokens.ABSTRACT_KEYWORD) || (inInterface && property.getter == null)
        val group = if (abstract) 0 else visibilityRank(property) + 1
        return listOf(3, group) + name
    }

    /** The parts of a key for a class or an object: its visibility, its kind, then its name. */
    private fun typeKey(type: KtClassOrObject): List<Comparable<*>> {
        return listOf(visibilityRank(type), kindRank(type)) + nameKey(type.name.orEmpty())
    }
}
