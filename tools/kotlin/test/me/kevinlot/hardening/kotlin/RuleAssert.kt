package me.kevinlot.hardening.kotlin

import org.junit.jupiter.api.Assertions.assertEquals

/** A place in a code, from 1. */
data class Position(
    val column: Int,
    val line: Int,
)

/** The checks of a rule on a code, in the form of the tests of ktlint. */
class RuleAssert(
    private val code: String,
    private val create: () -> HardeningRule,
) {
    /** The only finding is at [line] and [column], with [message], and the fix corrects it. */
    fun hasLintViolation(
        line: Int,
        column: Int,
        message: String,
    ): RuleAssert {
        assertEquals(
            listOf(Violation(column, true, line, message)),
            violations(),
        )
        return this
    }

    /** The only finding is at [line] and [column], with [message], and the fix leaves the code as it is. */
    fun hasLintViolationWithoutAutoCorrect(
        line: Int,
        column: Int,
        message: String,
    ) {
        assertEquals(
            listOf(Violation(column, false, line, message)),
            violations(),
        )
        assertEquals(code, fixed())
    }

    /** No finding, and the fix leaves the code as it is. */
    fun hasNoLintViolations() {
        assertEquals(emptyList<Violation>(), violations())
        assertEquals(code, fixed())
    }

    /** The fix of the rule gives [expected]. */
    fun isFormattedAs(expected: String) {
        assertEquals(expected, fixed())
    }

    private fun fixed(): String {
        val file = parse("Test.kt", code)
        create().run(
            file,
            fix = true,
            findings = mutableListOf(),
        )
        return file.text
    }

    private fun violations(): List<Violation> {
        val findings = mutableListOf<Finding>()
        create().run(
            parse("Test.kt", code),
            findings = findings,
            fix = false,
        )
        return findings.map { finding ->
            val position = linePosition(code, finding.offset)
            Violation(
                position.column,
                finding.fixable,
                position.line,
                finding.message,
            )
        }
    }

    private data class Violation(
        val column: Int,
        val fixable: Boolean,
        val line: Int,
        val message: String,
    )
}

/** The function that gives the checks of the rule that [create] makes, for a code. */
fun assertThatRule(create: () -> HardeningRule): (String) -> RuleAssert {
    return { code -> RuleAssert(code, create) }
}

/** The line and the column of [offset] in [code], from 1. */
fun linePosition(
    code: String,
    offset: Int,
): Position {
    val before = code.substring(0, offset)
    return Position(
        column = offset - before.lastIndexOf('\n'),
        line = before.count { it == '\n' } + 1,
    )
}
