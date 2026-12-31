package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.Emit
import me.kevinlot.hardening.kotlin.HardeningRule
import me.kevinlot.hardening.kotlin.RuleName
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.psi.KtCallExpression
import org.jetbrains.kotlin.psi.KtCatchClause
import org.jetbrains.kotlin.psi.KtUserType

private const val MESSAGE = "it is too general, or it catches a bug: catch the exact exception that the library throws"

/** The functions that catch all the types: those of `kotlin.Result`, of a `Flow` and of a `CompletableFuture`. */
private val CALLS = setOf(
    "catch",
    "exceptionally",
    "mapCatching",
    "recoverCatching",
    "runCatching",
)

/** The exceptions that are too general, and those that tell a bug: `error()`, `check()` and `require()` throw them. */
private val EXCEPTIONS = setOf(
    "ArithmeticException",
    "ArrayIndexOutOfBoundsException",
    "ClassCastException",
    "ConcurrentModificationException",
    "Exception",
    "IllegalArgumentException",
    "IllegalStateException",
    "IndexOutOfBoundsException",
    "NoSuchElementException",
    "NullPointerException",
    "RuntimeException",
    "StringIndexOutOfBoundsException",
    "Throwable",
    "UninitializedPropertyAccessException",
    "UnsupportedOperationException",
)

/**
 * Checks the rule prompts-export/apply-guidelines-generated/rules/typed-errors.md: a `catch` names the exception of a
 * library. A type whose name ends with `Error` is a bug too, such as `StackOverflowError`.
 */
// hardening-rule: typed-errors
class CatchOnlyExceptionRule : HardeningRule(
    ruleName = RuleName("catch_only_exception"),
) {
    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        when (val element = node.psi) {
            is KtCallExpression -> {
                val callee = element.calleeExpression ?: return
                if (callee.text in CALLS) emit(
                    callee.textOffset,
                    "`${callee.text}`: $MESSAGE",
                    false,
                )
            }
            is KtCatchClause -> {
                val type = element.catchParameter?.typeReference ?: return
                val name = (type.typeElement as? KtUserType)?.referencedName ?: return
                if (name in EXCEPTIONS || name.endsWith("Error")) emit(
                    type.textOffset,
                    "`$name`: $MESSAGE",
                    false,
                )
            }
        }
    }
}
