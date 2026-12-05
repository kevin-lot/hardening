package me.kevinlot.hardening.ktlint

import com.pinterest.ktlint.rule.engine.core.api.AutocorrectDecision
import com.pinterest.ktlint.rule.engine.core.api.ElementType
import com.pinterest.ktlint.rule.engine.core.api.Rule
import com.pinterest.ktlint.rule.engine.core.api.RuleAutocorrectApproveHandler
import com.pinterest.ktlint.rule.engine.core.api.RuleId
import com.pinterest.ktlint.rule.engine.core.api.ifAutocorrectAllowed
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
 * Checks the rule "Order" of ~/Documents/dev/CLAUDE.md for named arguments: they are in alphabetical order.
 * Kotlin runs the arguments in the order of the source, so the fix sorts only values that run no code.
 */
class SortedArgumentsRule :
    Rule(about = HARDENING, ruleId = RuleId("hardening:sorted-arguments")),
    RuleAutocorrectApproveHandler {
    override fun beforeVisitChildNodes(
        node: ASTNode,
        emit: (offset: Int, errorMessage: String, canBeAutoCorrected: Boolean) -> AutocorrectDecision,
    ) {
        if (node.elementType != ElementType.VALUE_ARGUMENT_LIST) return
        val list = node.psi as? KtValueArgumentList ?: return
        val named = list.arguments.filter { it.isNamed() }
        if (named.size < 2) return
        // A positional argument after a named one: the names keep the positions, so the list stays as it is.
        if (list.arguments.takeLast(named.size) != named) return
        val sorted = named.sortedBy { name(it) }
        val first = named.indices.firstOrNull { named[it] != sorted[it] } ?: return
        val argument = named[first]
        val offset = argument.getArgumentName()?.textOffset ?: argument.textOffset
        emit(offset, "The named argument '${name(argument)}' is not in alphabetical order", fixable(list, named))
            .ifAutocorrectAllowed { sort(list, named, sorted) }
    }

    /** No comment between the arguments, and no value that runs code. */
    private fun fixable(
        list: KtValueArgumentList,
        named: List<KtValueArgument>,
    ): Boolean {
        if (list.node.getChildren(null).any { it.psi is PsiComment }) return false
        return named.all { runsNoCode(it.getArgumentExpression()) }
    }

    private fun name(argument: KtValueArgument): String = argument.getArgumentName()?.asName?.asString().orEmpty()

    /** A value whose place in the list does not matter: a literal, a name, a lambda or a reference. */
    private fun runsNoCode(expression: KtExpression?): Boolean = when (expression) {
        is KtCallableReferenceExpression, is KtClassLiteralExpression, is KtConstantExpression -> true
        is KtLambdaExpression, is KtNameReferenceExpression, is KtThisExpression -> true
        is KtDotQualifiedExpression -> {
            runsNoCode(expression.receiverExpression) && expression.selectorExpression is KtNameReferenceExpression
        }
        is KtParenthesizedExpression -> runsNoCode(expression.expression)
        is KtPrefixExpression -> expression.operationToken == KtTokens.MINUS && expression.baseExpression is KtConstantExpression
        is KtStringTemplateExpression -> expression.entries.all { it.expression == null || runsNoCode(it.expression) }
        else -> false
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
