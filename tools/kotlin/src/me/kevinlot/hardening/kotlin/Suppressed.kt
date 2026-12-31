package me.kevinlot.hardening.kotlin

import org.jetbrains.kotlin.com.intellij.psi.PsiElement
import org.jetbrains.kotlin.psi.KtAnnotated

private const val RULE_SET = "hardening"
private val SUPPRESSIONS = setOf("Suppress", "SuppressWarnings")

/**
 * True when a `@Suppress` on the element or a parent names the rule, or `all`: the rule does not report, and its fix
 * does not run.
 */
fun PsiElement.isSuppressed(rule: RuleName): Boolean {
    val ids = setOf(
        "all",
        "ALL",
        "All",
        rule.value,
        "$RULE_SET:${rule.value}",
        "$RULE_SET.${rule.value}",
    )
    return generateSequence(this) { it.parent }
        .filterIsInstance<KtAnnotated>()
        .flatMap { it.annotationEntries }
        .filter { it.typeReference?.text in SUPPRESSIONS }
        .flatMap { it.valueArguments }
        // A declared type: the inferred one has an annotation that is not on the classpath.
        .mapNotNull<_, String> { it.getArgumentExpression()?.text }
        .any { it.replace("\"", "") in ids }
}
