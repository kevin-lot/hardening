package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.ElementType
import me.kevinlot.hardening.kotlin.Emit
import me.kevinlot.hardening.kotlin.HardeningRule
import me.kevinlot.hardening.kotlin.RuleName
import me.kevinlot.hardening.kotlin.compareKeys
import me.kevinlot.hardening.kotlin.ifAutocorrectAllowed
import me.kevinlot.hardening.kotlin.nameKey
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.com.intellij.psi.PsiComment
import org.jetbrains.kotlin.lexer.KtTokens
import org.jetbrains.kotlin.psi.KtCallableReferenceExpression
import org.jetbrains.kotlin.psi.KtClassLiteralExpression
import org.jetbrains.kotlin.psi.KtConstantExpression
import org.jetbrains.kotlin.psi.KtDotQualifiedExpression
import org.jetbrains.kotlin.psi.KtExpression
import org.jetbrains.kotlin.psi.KtLambdaExpression
import org.jetbrains.kotlin.psi.KtNameReferenceExpression
import org.jetbrains.kotlin.psi.KtParenthesizedExpression
import org.jetbrains.kotlin.psi.KtPrefixExpression
import org.jetbrains.kotlin.psi.KtStringTemplateExpression
import org.jetbrains.kotlin.psi.KtThisExpression
import org.jetbrains.kotlin.psi.KtValueArgument
import org.jetbrains.kotlin.psi.KtValueArgumentList

/**
 * Checks the rule prompts-export/apply-guidelines-generated/rules/order-kotlin.md for the named arguments. Kotlin runs
 * them in the order of the source: a call with a value that runs code is not checked.
 */
// hardening-rule: order-kotlin
class SortedArgumentsRule : HardeningRule(
    ruleName = RuleName("sorted_arguments"),
) {
    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        if (node.elementType != ElementType.VALUE_ARGUMENT_LIST) return
        val list = node.psi as? KtValueArgumentList ?: return
        val named = list
            .arguments
            .filter { it.isNamed() }
        if (named.size < 2) return
        // A positional argument after a named one: the names keep the positions, so the list stays as it is.
        if (list.arguments.takeLast(named.size) != named) return
        // A value that runs code keeps its place: Kotlin runs the arguments in the order of the source.
        if (!named.all { runsNoCode(it.getArgumentExpression()) }) return
        val sorted = named.sortedWith { a, b -> compareKeys(nameKey(name(a)), nameKey(name(b))) }
        val first = named
            .indices
            .firstOrNull { named[it] != sorted[it] }
            ?: return
        val argument = named[first]
        val offset = argument
            .getArgumentName()
            ?.textOffset
            ?: argument.textOffset
        val message = "The named argument '${name(argument)}' is not in alphabetical order"
        emit(offset, message, fixable(list)).ifAutocorrectAllowed { sort(list, named, sorted) }
    }

    /** No comment between the arguments: it would stay in its place. */
    private fun fixable(list: KtValueArgumentList): Boolean {
        return list
            .node
            .getChildren(null)
            .none { it.psi is PsiComment }
    }

    private fun name(argument: KtValueArgument): String {
        return argument
            .getArgumentName()
            ?.asName
            ?.asString()
            .orEmpty()
    }

    /** A value whose place in the list does not matter: a literal, a name, a lambda or a reference. */
    private fun runsNoCode(expression: KtExpression?): Boolean {
        return when (expression) {
            is KtCallableReferenceExpression,
            is KtClassLiteralExpression,
            is KtConstantExpression -> true
            is KtLambdaExpression,
            is KtNameReferenceExpression,
            is KtThisExpression -> true
            is KtDotQualifiedExpression -> {
                runsNoCode(expression.receiverExpression) && expression.selectorExpression is KtNameReferenceExpression
            }
            is KtParenthesizedExpression -> runsNoCode(expression.expression)
            is KtPrefixExpression -> {
                expression.operationToken == KtTokens.MINUS && expression.baseExpression is KtConstantExpression
            }
            is KtStringTemplateExpression -> {
                expression
                    .entries
                    .all { it.expression == null || runsNoCode(it.expression) }
            }
            else -> false
        }
    }

    /** Puts a copy of each sorted argument in the place of the argument at its index. */
    private fun sort(
        list: KtValueArgumentList,
        named: List<KtValueArgument>,
        sorted: List<KtValueArgument>,
    ) {
        val copies = sorted.map { it.node.clone() as ASTNode }
        named.forEachIndexed { index, argument -> list.node.replaceChild(argument.node, copies[index]) }
    }
}
