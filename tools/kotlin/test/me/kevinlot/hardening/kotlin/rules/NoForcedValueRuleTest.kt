package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.LineWidth
import me.kevinlot.hardening.kotlin.assertThatRule
import me.kevinlot.hardening.kotlin.findings
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test
import org.junit.jupiter.params.ParameterizedTest
import org.junit.jupiter.params.provider.CsvSource
import org.junit.jupiter.params.provider.ValueSource

private const val MESSAGE = "forces a value that can be null: write `?: return`, a `when`, or `?: error(…)` with the reason"

class NoForcedValueRuleTest {
    private val assertThatRule = assertThatRule { NoForcedValueRule() }

    @Test
    fun `a forced value in a test is reported`() {
        assertEquals(
            1,
            findings(
                "/p/src/test/kotlin/A.kt",
                "val b = a!!\n",
                LineWidth.NONE,
            ).size,
        )
    }

    @ParameterizedTest
    @CsvSource(
        "fun f(a: String?) = a!!, 22, !!",
        "fun f(a: String?) = a!!.length, 22, !!",
        "fun f(a: List<String?>) = a[0]!!, 31, !!",
        "fun f(a: String?) = \"\${a!!}\", 25, !!",
        "fun f(a: String?) = requireNotNull(a), 21, requireNotNull",
        "fun f(a: String?) = kotlin.checkNotNull(a) { 1 }, 28, checkNotNull",
        "fun f(a: List<String?>) = a.map(::requireNotNull), 35, requireNotNull",
    )
    fun `a forced value is reported`(
        code: String,
        column: Int,
        name: String,
    ) {
        assertThatRule("$code\n").hasLintViolationWithoutAutoCorrect(1, column, "`$name` $MESSAGE")
    }

    @ParameterizedTest
    @ValueSource(
        strings = [
            "fun f(a: String?) = a ?: error(\"No a.\")",
            "fun f(a: Int) { check(a > 0); require(a > 0) }",
            "fun f(a: String?) = a?.length ?: 0",
            "fun f(a: Boolean) = !(!a)",
            "fun f(a: Boolean) = !!a",
            "val a = \"!!\"",
        ],
    )
    fun `another form is permitted`(code: String) {
        assertThatRule("$code\n").hasNoLintViolations()
    }
}
