package me.kevinlot.hardening.ktlint.rules

import com.pinterest.ktlint.test.KtLintAssertThat.Companion.assertThatRule
import org.junit.jupiter.api.Test

class SortedFunctionsRuleTest {
    private val assertThatRule = assertThatRule { SortedFunctionsRule() }

    @Test
    fun `a comment at the end of a line is reported only`() {
        val code = "fun b() {} // Why b.\nfun a() {}\n"
        assertThatRule(code).hasLintViolationWithoutAutoCorrect(1, 5, message("b"))
    }

    @Test
    fun `a comment just above a function moves with it`() {
        val code = "// Why b.\n// Still b.\nfun b() {}\n\n// Why a.\nfun a() {}\n"
        val formatted = "// Why a.\nfun a() {}\n\n// Why b.\n// Still b.\nfun b() {}\n"
        assertThatRule(code).hasLintViolation(3, 5, message("b")).isFormattedAs(formatted)
    }

    @Test
    fun `a property keeps its place`() {
        val code = "class C {\n    val x = 1\n\n    fun b() {}\n\n    val y = 2\n\n    fun a() {}\n}\n"
        val formatted = "class C {\n    val x = 1\n\n    fun a() {}\n\n    val y = 2\n\n    fun b() {}\n}\n"
        assertThatRule(code).hasLintViolation(4, 9, message("b")).isFormattedAs(formatted)
    }

    @Test
    fun `a section comment is reported only`() {
        val code = "class C {\n    // ---- Section\n\n    fun b() {}\n\n    fun a() {}\n}\n"
        assertThatRule(code).hasLintViolationWithoutAutoCorrect(4, 9, message("b"))
    }

    @Test
    fun `functions of a class are sorted with their doc and annotations`() {
        val code =
            "class C {\n    /** Bee. */\n    @Deprecated(\"x\")\n    private fun b() = 2\n\n    override fun a() = 1\n}\n"
        val formatted =
            "class C {\n    override fun a() = 1\n\n    /** Bee. */\n    @Deprecated(\"x\")\n    private fun b() = 2\n}\n"
        assertThatRule(code).hasLintViolation(4, 17, message("b")).isFormattedAs(formatted)
    }

    @Test
    fun `functions of a file are sorted`() {
        assertThatRule("fun b() {}\n\nfun a() {}\n").hasLintViolation(1, 5, message("b")).isFormattedAs("fun a() {}\n\nfun b() {}\n")
    }

    @Test
    fun `local functions are not checked`() {
        assertThatRule("fun f() {\n    fun b() {}\n    fun a() {}\n}\n").hasNoLintViolations()
    }

    @Test
    fun `overloads keep their order`() {
        assertThatRule("fun a(x: Int) {}\n\nfun a(x: String) {}\n\nfun b() {}\n").hasNoLintViolations()
    }

    @Test
    fun `public functions come before private ones`() {
        val code = "class C {\n    private fun a() = 1\n\n    fun b() = 2\n}\n"
        val formatted = "class C {\n    fun b() = 2\n\n    private fun a() = 1\n}\n"
        assertThatRule(code).hasLintViolation(2, 17, message("a")).isFormattedAs(formatted)
    }

    @Test
    fun `test names in backticks are sorted by their text`() {
        val code = "class T {\n    fun `b test`() {}\n\n    fun `a test`() {}\n}\n"
        val formatted = "class T {\n    fun `a test`() {}\n\n    fun `b test`() {}\n}\n"
        assertThatRule(code).hasLintViolation(2, 9, message("b test")).isFormattedAs(formatted)
    }

    private fun message(name: String) = "The function '$name' is not in order: public, then private, each by name"
}
