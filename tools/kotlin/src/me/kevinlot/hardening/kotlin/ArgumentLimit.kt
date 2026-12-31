package me.kevinlot.hardening.kotlin

import org.jetbrains.kotlin.com.intellij.psi.PsiElement
import org.jetbrains.kotlin.com.intellij.psi.util.PsiTreeUtil
import org.jetbrains.kotlin.psi.KtAnnotationEntry
import org.jetbrains.kotlin.psi.KtCallElement
import org.jetbrains.kotlin.psi.KtCallExpression
import org.jetbrains.kotlin.psi.KtExpression
import org.jetbrains.kotlin.psi.KtLambdaArgument
import org.jetbrains.kotlin.psi.KtNameReferenceExpression
import org.jetbrains.kotlin.psi.KtQualifiedExpression
import org.jetbrains.kotlin.psi.KtStringTemplateEntry
import org.jetbrains.kotlin.psi.KtValueArgument

/** The most characters of the arguments that stay on one line. */
@JvmInline
value class ArgumentLimit(
    val value: Int,
) {
    companion object {
        /** The limit of the rule. */
        val DEFAULT = ArgumentLimit(40)

        /** No limit, for a run without the rule. */
        val NONE = ArgumentLimit(Int.MAX_VALUE)
    }
}

/** The id of the limit, for the rules that run. The layout applies it. */
val ONE_ARGUMENT_PER_LINE = RuleName("one_argument_per_line")

/**
 * Whether each argument of [call] has its own line: 2 arguments or more over the limit, the callback too, or the only
 * argument of a call that is over it. Checks prompts-export/apply-guidelines-generated/rules/one-argument-per-line.md.
 */
// hardening-rule: one-argument-per-line
fun hasArgumentLines(
    call: KtCallElement,
    limit: ArgumentLimit,
): Boolean {
    if (!hasArguments(call) || !hasLimit(call)) return false
    if (call.valueArguments.size > 1 && isOverLimit(call, limit)) return true
    val outer = outerCall(call) ?: return false
    return isOverLimit(outer, limit) && !hasInnerLines(call, limit)
}

/** Whether the only argument of [call] is a call that has the lines. */
fun hasInnerLines(
    call: KtCallElement,
    limit: ArgumentLimit,
): Boolean {
    return hasLimit(call) && innerCall(call) != null && isOverLimit(call, limit)
}

/** The call that is the only argument of [call], when it has arguments: `b(c)` in `a(b(c))`. */
fun innerCall(call: KtCallElement): KtCallExpression? {
    val argument = call
        .valueArguments
        .singleOrNull()
        ?: return null
    if (argument is KtLambdaArgument) return null
    return calledFunction(argument.getArgumentExpression())?.takeIf { hasArguments(it) }
}

/** The call of [expression]: `b(c)`, or `A.b(c)` after the name of a class. A chain is not one. */
private fun calledFunction(expression: KtExpression?): KtCallExpression? {
    val link = expression as? KtQualifiedExpression ?: return expression as? KtCallExpression
    val receiver = link.receiverExpression
    val name = (receiver as? KtQualifiedExpression)?.selectorExpression ?: receiver
    if (name !is KtNameReferenceExpression || !name.text.first().isUpperCase()) return null
    return link.selectorExpression as? KtCallExpression
}

private fun hasArguments(call: KtCallElement): Boolean {
    return call
        .valueArgumentList
        ?.arguments
        .orEmpty()
        .isNotEmpty()
}

/** An annotation and a call in a string have no limit. */
private fun hasLimit(call: KtCallElement): Boolean {
    return call !is KtAnnotationEntry && PsiTreeUtil.getParentOfType(call, KtStringTemplateEntry::class.java) == null
}

/** The length on one line of the code between the parentheses, and of the callback after them. */
private fun isOverLimit(
    call: KtCallElement,
    limit: ArgumentLimit,
): Boolean {
    val list = call.valueArgumentList ?: return false
    val callback = call
        .valueArguments
        .lastOrNull() as? KtLambdaArgument
    // The space before the callback counts, and the parentheses do not.
    val callbackLength = if (callback == null) 0 else codeLength(callback) + 1
    return codeLength(list) - 2 + callbackLength > limit.value
}

/** The call whose only argument is [call]. The parent of a class has its own rule. */
private fun outerCall(call: KtCallElement): KtCallElement? {
    var argument: PsiElement? = call.parent
    if (argument is KtQualifiedExpression) argument = argument.parent
    if (argument !is KtValueArgument) return null
    val outer = argument.parent?.parent as? KtCallElement ?: return null
    return outer.takeIf { !isParent(it) && innerCall(it) == call }
}
