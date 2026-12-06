package me.kevinlot.hardening.ktlint.rules

import com.pinterest.ktlint.test.KtLintAssertThat.Companion.assertThatRule
import org.junit.jupiter.api.Test

class SortedArgumentsRuleTest {
    private val assertThatRule = assertThatRule { SortedArgumentsRule() }

    @Test
    fun `a call that runs code in a value is not checked`() {
        assertThatRule("val x = f(b = g(), a = 1)\n").hasNoLintViolations()
    }

    @Test
    fun `a comment between the arguments is reported only`() {
        val code = "val x =\n    f(\n        // The width first.\n        b = 2,\n        a = 1,\n    )\n"
        assertThatRule(code).hasLintViolationWithoutAutoCorrect(4, 9, message("b"))
    }

    @Test
    fun `a positional argument after the named ones keeps the list`() {
        assertThatRule("val x = f(b = 2, a = 1, 3)\n").hasNoLintViolations()
    }

    @Test
    fun `a suppression keeps the order`() {
        val code =
            "// The months in calendar order: the picker shows them so.\n" +
                "@Suppress(\"ktlint:hardening:sorted-arguments\")\nval x = f(march = 3, april = 4)\n"
        assertThatRule(code).hasNoLintViolations()
    }

    @Test
    fun `an annotation is sorted`() {
        assertThatRule("@Foo(b = 2, a = 1)\nval x = 1\n")
            .hasLintViolation(1, 6, message("b"))
            .isFormattedAs("@Foo(a = 1, b = 2)\nval x = 1\n")
    }

    @Test
    fun `named arguments after positional ones are sorted`() {
        assertThatRule("val x = f(0, c = 3, a = 1, b = 2)\n")
            .hasLintViolation(1, 14, message("c"))
            .isFormattedAs("val x = f(0, a = 1, b = 2, c = 3)\n")
    }

    @Test
    fun `names are sorted without case`() {
        assertThatRule("val x = f(apply = 1, Zoom = 2)\n").hasNoLintViolations()
    }

    @Test
    fun `one named argument is in order`() {
        assertThatRule("val x = f(2, a = 1)\n").hasNoLintViolations()
    }

    @Test
    fun `sorted named arguments are in order`() {
        assertThatRule("val x = f(a = 1, b = 2) { it }\n").hasNoLintViolations()
    }

    @Test
    fun `the trailing lambda stays last`() {
        assertThatRule("val x = f(b = 2, a = 1) { it }\n")
            .hasLintViolation(1, 11, message("b"))
            .isFormattedAs("val x = f(a = 1, b = 2) { it }\n")
    }

    @Test
    fun `values that run no code are sorted on their lines`() {
        val code =
            "val x =\n    f(\n        c = Color.Red,\n        b = \"\$name px\",\n        a = { g() },\n        d = -1,\n    )\n"
        val formatted =
            "val x =\n    f(\n        a = { g() },\n        b = \"\$name px\",\n        c = Color.Red,\n        d = -1,\n    )\n"
        assertThatRule(code).hasLintViolation(3, 9, message("c")).isFormattedAs(formatted)
    }

    private fun message(name: String) = "The named argument '$name' is not in alphabetical order"
}
