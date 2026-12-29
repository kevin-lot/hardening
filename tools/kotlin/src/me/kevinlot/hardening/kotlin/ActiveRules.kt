package me.kevinlot.hardening.kotlin

/** The rules that run: those of [names], or all of them when it is null. */
class ActiveRules(
    private val names: Set<RuleName>?,
) {
    fun has(rule: RuleName): Boolean = names == null || rule in names
}
