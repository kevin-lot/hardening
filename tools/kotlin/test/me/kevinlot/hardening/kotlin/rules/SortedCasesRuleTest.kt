package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.assertThatRule
import org.junit.jupiter.api.Test

class SortedCasesRuleTest {
    private val assertThatRule = assertThatRule { SortedCasesRule() }

    @Test
    fun `a guard keeps the order`() {
        assertThatRule(choice("B if y -> 1", "A -> 2")).hasNoLintViolations()
    }

    @Test
    fun `a variable keeps the order`() {
        assertThatRule(choice("b -> 1", "a -> 2", "else -> 3")).hasNoLintViolations()
    }

    @Test
    fun `a when without a subject keeps the order`() {
        assertThatRule("val x = when {\n    B -> 1\n    A -> 2\n    else -> 3\n}\n").hasNoLintViolations()
    }

    @Test
    fun `enum values are sorted`() {
        assertThatRule(choice(
            "Color.RED, Color.WHITE -> 1",
            "Color.BLUE -> 2",
        ))
            .hasLintViolationWithoutAutoCorrect(3, 5, message("Color.BLUE"))
    }

    @Test
    fun `numbers are sorted by value`() {
        assertThatRule(choice(
            "-1 -> 0",
            "2 -> 1",
            "10L -> 2",
            "0x10 -> 3",
            "1_000 -> 4",
            "else -> 5",
        ))
            .hasNoLintViolations()
        assertThatRule(choice("10 -> 1", "2 -> 2", "else -> 3")).hasLintViolationWithoutAutoCorrect(3, 5, message("2"))
    }

    @Test
    fun `texts are sorted`() {
        assertThatRule(choice(
            "\"b\" -> 1",
            "\"a\" -> 2",
            "else -> 3",
        ))
            .hasLintViolationWithoutAutoCorrect(3, 5, message("\"a\""))
    }

    @Test
    fun `types and ranges keep the order`() {
        assertThatRule(choice(
            "is String -> 1",
            "is Int -> 2",
            "else -> 3",
        )).hasNoLintViolations()
        assertThatRule(choice(
            "in 5..9 -> 1",
            "2 -> 2",
            "1 -> 3",
            "else -> 4",
        )).hasNoLintViolations()
    }

    private fun choice(vararg cases: String): String {
        return "val x = when (y) {\n${cases.joinToString("") { "    $it\n" }}}\n"
    }

    private fun message(case: String): String {
        return "The case '$case' is not in order"
    }
}
