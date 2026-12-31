package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.Emit
import me.kevinlot.hardening.kotlin.HardeningRule
import me.kevinlot.hardening.kotlin.RuleName
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.lexer.KtTokens
import org.jetbrains.kotlin.psi.KtCallableDeclaration
import org.jetbrains.kotlin.psi.KtDeclaration
import org.jetbrains.kotlin.psi.KtFunctionType
import org.jetbrains.kotlin.psi.KtNamedFunction
import org.jetbrains.kotlin.psi.KtNullableType
import org.jetbrains.kotlin.psi.KtParameter
import org.jetbrains.kotlin.psi.KtProperty
import org.jetbrains.kotlin.psi.KtTypeElement
import org.jetbrains.kotlin.psi.KtUserType
import org.jetbrains.kotlin.psi.psiUtil.containingClass
import org.jetbrains.kotlin.psi.psiUtil.getStrictParentOfType

/** The name of an identifier: `id`, `podcastId`, `podcast_id`, `PODCAST_ID`. `GRID` is not one. */
private val IDENTIFIER = Regex("(^_*(id|ID)|_(id|ID)|[a-z0-9]I[dD])$")

/**
 * Checks the rule prompts-export/apply-guidelines-generated/rules/value-objects.md: an identifier has its own type in a
 * parameter, a return type and a field. A type that the code does not write needs the compiler: the review.
 */
// hardening-rule: value-objects
class TypedIdentifierRule : HardeningRule(
    ruleName = RuleName("typed_identifier"),
) {
    private companion object {
        val DECIMALS = setOf("Double", "Float")
        val INTEGERS = setOf(
            "Byte",
            "Int",
            "Long",
            "Short",
            "UByte",
            "UInt",
            "ULong",
            "UShort",
        )
        val OTHERS = setOf(
            "Any",
            "BigInteger",
            "Char",
            "CharSequence",
            "File",
            "Instant",
            "Path",
            "String",
            "URI",
            "URL",
            "UUID",
            "Uri",
            "Uuid",
        )
        val GENERAL = DECIMALS + INTEGERS + OTHERS
    }

    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        val declaration = node.psi as? KtCallableDeclaration ?: return
        val name = declaration.nameIdentifier ?: return
        if (!IDENTIFIER.containsMatchIn(name.text) || !isChecked(declaration)) return
        val type = generalType(declaration.typeReference?.typeElement) ?: return
        emit(
            name.textOffset,
            "The identifier '${name.text}' has the general type '$type': write a value class",
            false,
        )
    }

    /** The name of [type] when it is a general type, also when it can be null. */
    private fun generalType(type: KtTypeElement?): String? {
        return when (type) {
            is KtNullableType -> generalType(type.innerType)
            is KtUserType -> type.referencedName?.takeIf { it in GENERAL }
            else -> null
        }
    }

    /** Whether [declaration] is a function, a field or a parameter whose type the code chooses. */
    private fun isChecked(declaration: KtCallableDeclaration): Boolean {
        if (declaration.hasModifier(KtTokens.OVERRIDE_KEYWORD)) return false
        return when (declaration) {
            is KtNamedFunction -> true
            is KtParameter -> isCheckedParameter(declaration)
            is KtProperty -> !declaration.isLocal
            else -> false
        }
    }

    /** The field of a value class holds the general type, and an `override` has the types of its parent. */
    private fun isCheckedParameter(parameter: KtParameter): Boolean {
        if (parameter.getStrictParentOfType<KtFunctionType>() != null) return true
        if (parameter.hasValOrVar() && parameter.containingClass()?.hasModifier(KtTokens.VALUE_KEYWORD) == true) {
            return false
        }
        return parameter.getStrictParentOfType<KtDeclaration>()?.hasModifier(KtTokens.OVERRIDE_KEYWORD) != true
    }
}
