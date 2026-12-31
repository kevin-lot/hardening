package me.kevinlot.hardening.kotlin

import org.jetbrains.kotlin.lexer.KtTokens
import org.jetbrains.kotlin.psi.KtModifierListOwner
import org.jetbrains.kotlin.psi.KtParameterList

/** The visibilities, in their order: from the most open to the most closed. */
private val VISIBILITIES = listOf(
    KtTokens.INTERNAL_KEYWORD,
    KtTokens.PROTECTED_KEYWORD,
    KtTokens.PRIVATE_KEYWORD,
)

/** Compares two keys part by part: a number or a text. A shorter key that is a start of the other comes first. */
fun compareKeys(
    a: List<Comparable<*>>,
    b: List<Comparable<*>>,
): Int {
    for (index in 0 until minOf(a.size, b.size)) {
        @Suppress("UNCHECKED_CAST")
        val order = (a[index] as Comparable<Any>).compareTo(b[index])
        if (order != 0) return order
    }
    return a
        .size
        .compareTo(b.size)
}

/** The parts of a key for [name]: the name without case first, then the case decides. */
fun nameKey(name: String): List<Comparable<*>> {
    return listOf(name.lowercase(), name)
}

/** The key of [list], as if it was on one line: the line breaks and the trailing comma must not change the order. */
fun parametersKey(list: KtParameterList?): String {
    return list
        ?.parameters
        .orEmpty()
        .joinToString(
            postfix = ")",
            prefix = "(",
        ) { it.text.replace(Regex("\\s+"), " ") }
}

/** The rank of the visibility of [owner]: 0 public, 1 internal, 2 protected, 3 private. */
fun visibilityRank(owner: KtModifierListOwner): Int {
    return VISIBILITIES.indexOfFirst { owner.hasModifier(it) } + 1
}
