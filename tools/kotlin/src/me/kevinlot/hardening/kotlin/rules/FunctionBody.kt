package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.Edit
import me.kevinlot.hardening.kotlin.Finding
import me.kevinlot.hardening.kotlin.RuleName
import me.kevinlot.hardening.kotlin.TextRule
import me.kevinlot.hardening.kotlin.applyEdits
import me.kevinlot.hardening.kotlin.indent
import me.kevinlot.hardening.kotlin.isSuppressed
import me.kevinlot.hardening.kotlin.parse
import me.kevinlot.hardening.kotlin.shift
import org.jetbrains.kotlin.com.intellij.psi.PsiElement
import org.jetbrains.kotlin.com.intellij.psi.util.PsiTreeUtil
import org.jetbrains.kotlin.lexer.KtTokens
import org.jetbrains.kotlin.psi.KtBinaryExpression
import org.jetbrains.kotlin.psi.KtConstantExpression
import org.jetbrains.kotlin.psi.KtDeclarationWithBody
import org.jetbrains.kotlin.psi.KtExpression
import org.jetbrains.kotlin.psi.KtFile
import org.jetbrains.kotlin.psi.KtIfExpression
import org.jetbrains.kotlin.psi.KtIsExpression
import org.jetbrains.kotlin.psi.KtNamedFunction
import org.jetbrains.kotlin.psi.KtPropertyAccessor
import org.jetbrains.kotlin.psi.KtStringTemplateExpression
import org.jetbrains.kotlin.psi.KtThrowExpression

/** The operators that give a `Boolean`, on all types. */
private val BOOLEAN_OPERATORS = setOf(
    KtTokens.ANDAND,
    KtTokens.EQEQ,
    KtTokens.EQEQEQ,
    KtTokens.EXCLEQ,
    KtTokens.EXCLEQEQEQ,
    KtTokens.GT,
    KtTokens.GTEQ,
    KtTokens.IN_KEYWORD,
    KtTokens.LT,
    KtTokens.LTEQ,
    KtTokens.NOT_IN,
    KtTokens.OROR,
)

/** The functions of `Any`: the text does not need their type, the language gives it. */
private val FUNCTIONS_OF_ANY = mapOf(
    "equals" to "Boolean",
    "hashCode" to "Int",
    "toString" to "String",
)

/** The types that give no value. */
private val NO_VALUE = setOf("Nothing", "Unit")

/** A number that is an `Int` without a suffix. A longer one can be a `Long`. */
private val SMALL_NUMBER = Regex("[0-9]{1,9}")

/** The annotations of JUnit whose function gives no value: JUnit refuses the others. */
private val TEST_ANNOTATIONS = setOf(
    "AfterAll",
    "AfterEach",
    "BeforeAll",
    "BeforeEach",
    "ParameterizedTest",
    "RepeatedTest",
    "Test",
)

/**
 * A function with a name has a block, not a body after a `=` (rule function-body). The fix writes the block when the
 * text gives the type of the value. Checks the rule prompts-export/apply-guidelines-generated/rules/function-body.md.
 */
// hardening-rule: function-body
class FunctionBody : TextRule {
    private companion object {
        const val MESSAGE = "A function with a name has a block with a `return`, not a body after a `=`"
    }

    override val findings = mutableListOf<Finding>()

    override val ruleName = RuleName("function_body")

    @IgnorableReturnValue
    override fun run(
        file: KtFile,
        fix: Boolean,
    ): String {
        findings.clear()
        var current = file
        // A function inside the body of another one waits for the next round: its place changes.
        while (true) {
            val edits = mutableListOf<Edit>()
            var end = 0
            for (function in shortFunctions(current)) {
                val block = blockEdits(current.text, function)
                if (current === file) findings += finding(function, fixable = block.isNotEmpty())
                if (block.isEmpty() || function.textRange.startOffset < end) continue
                edits += block
                end = function.textRange.endOffset
            }
            if (!fix || edits.isEmpty()) return current.text
            current = parse(
                file.name,
                applyEdits(current.text, edits),
            )
        }
    }

    private fun finding(
        function: KtDeclarationWithBody,
        fixable: Boolean,
    ): Finding {
        val message = if (fixable || typeOf(function) != null) MESSAGE else "$MESSAGE (write its type first)"
        val offset = function.equalsToken?.textOffset ?: function.textOffset
        return Finding(
            fixable = fixable,
            message = message,
            offset = offset,
            rule = ruleName.value,
        )
    }

    /** The functions and the accessors of [file] with a `=`. A function without a name is a callback. */
    private fun shortFunctions(file: KtFile): List<KtDeclarationWithBody> {
        return PsiTreeUtil
            .findChildrenOfType(file, KtDeclarationWithBody::class.java)
            .filter { it.equalsToken != null && it.bodyExpression != null }
            .filter { it is KtPropertyAccessor || (it as? KtNamedFunction)?.nameIdentifier != null }
            .filter { !it.isSuppressed(ruleName) }
    }
}

/**
 * The edits that write the body of [function] in a block. Empty when its type is not known, or when a comment is before
 * its body.
 */
private fun blockEdits(
    code: String,
    function: KtDeclarationWithBody,
): List<Edit> {
    val body = function.bodyExpression ?: return emptyList()
    val equals = function.equalsToken ?: return emptyList()
    val type = typeOf(function) ?: return emptyList()
    val start = equals.textRange.startOffset
    if (code.substring(
        equals.textRange.endOffset,
        body.textRange.startOffset,
    ).isNotBlank()) return emptyList()
    val written = writtenType(function)
    // In a block without a type, the value is `Unit`.
    val typeEdit = typeEnd(function)
        .takeIf { written == null && type != "Unit" }
        ?.let { Edit(end = it, start = it, text = ": $type") }
    val space = if (code[start - 1].isWhitespace()) "" else " "
    if (type == "Unit" && body.text == "Unit") return listOf(Edit(
        end = body.textRange.endOffset,
        start = start,
        text = "$space{}",
    ))
    val outer = indent(code, start)
    val moved = outer.length + 4 - indent(code, body.textRange.startOffset).length
    // Without a `return`, the `if` is a statement, and the rule no_else refuses its `else`.
    val isElse = (body as? KtIfExpression)?.`else` != null
    val hasValue = body !is KtThrowExpression && (type !in NO_VALUE || isElse)
    // Kotlin reads the annotation in `return @Suppress("x") a` as a label.
    val isAnnotated = hasValue && code[body.textRange.startOffset] == '@'
    val word = if (hasValue) "return " else ""
    val open = if (isAnnotated) "(" else ""
    val close = if (isAnnotated) ")" else ""
    val head = Edit(
        end = body.textRange.startOffset,
        start = start,
        text = "$space{\n$outer    $word$open",
    )
    val tail = Edit(
        end = body.textRange.endOffset,
        start = body.textRange.endOffset,
        text = "$close\n$outer}",
    )
    return listOfNotNull(typeEdit, head) + shift(body, moved) + tail
}

/** The type that the text of [value] gives, or null when only the compiler knows it. */
private fun literalType(value: KtExpression?): String? {
    if (value is KtIsExpression) return "Boolean"
    if (value is KtStringTemplateExpression) return "String"
    if (value is KtThrowExpression) return "Nothing"
    if (value is KtBinaryExpression && value.operationToken in BOOLEAN_OPERATORS) return "Boolean"
    if (value is KtBinaryExpression && value.operationToken == KtTokens.PLUS) return literalType(value.left)
        .takeIf { it == "String" }
    if (value is KtConstantExpression && value.text in setOf("false", "true")) return "Boolean"
    if (value is KtConstantExpression && SMALL_NUMBER.matches(value.text)) return "Int"
    return "Unit".takeIf { value?.text == "Unit" }
}

/** Where the type of [function] goes. The type of an accessor is the one of its property. */
private fun typeEnd(function: KtDeclarationWithBody): Int {
    val property = (function as? KtPropertyAccessor)?.property
    val place: PsiElement? = property?.nameIdentifier ?: (function as? KtNamedFunction)?.valueParameterList
    return (place ?: function).textRange.endOffset
}

/** The type of the value of [function]: the one that is written, or the one that the text gives. */
private fun typeOf(function: KtDeclarationWithBody): String? {
    val written = writtenType(function)
    if (written != null) return written
    val named = function as? KtNamedFunction ?: return literalType(function.bodyExpression)
    if (named.annotationEntries.any { it.shortName?.asString() in TEST_ANNOTATIONS }) return "Unit"
    val inherited = FUNCTIONS_OF_ANY[named.name]
    val count = if (named.name == "equals") 1 else 0
    if (inherited != null && named.hasModifier(KtTokens.OVERRIDE_KEYWORD) && named.valueParameters.size == count) {
        return inherited
    }
    return literalType(named.bodyExpression)
}

private fun writtenType(function: KtDeclarationWithBody): String? {
    val accessor = function as? KtPropertyAccessor
    if (accessor?.isSetter == true) return "Unit"
    val type = accessor?.typeReference
        ?: accessor?.property?.typeReference
        ?: (function as? KtNamedFunction)?.typeReference
    return type?.text
}
