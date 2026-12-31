package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.assertThatRule
import org.junit.jupiter.api.Test

class SortedFunctionsRuleTest {
    private val assertThatRule = assertThatRule { SortedFunctionsRule() }

    @Test
    fun `a comment at the end of a line moves with its function`() {
        assertThatRule("fun b() {} // Why b.\nfun a() {}\n")
            .hasLintViolation(1, 5, message("b"))
            .isFormattedAs("fun a() {}\n\nfun b() {} // Why b.\n")
    }

    @Test
    fun `a comment just above a function moves with it`() {
        val code = "// Why b.\n// Still b.\nfun b() {}\n\n// Why a.\nfun a() {}\n"
        val formatted = "// Why a.\nfun a() {}\n\n// Why b.\n// Still b.\nfun b() {}\n"
        assertThatRule(code)
            .hasLintViolation(3, 5, message("b"))
            .isFormattedAs(formatted)
    }

    @Test
    fun `a function of an interface without a body is abstract`() {
        assertThatRule("interface I {\n    fun b(): Int\n\n    fun a() = b()\n}\n").hasNoLintViolations()
    }

    @Test
    fun `a line break in the parameters does not change the order`() {
        assertThatRule("fun a(code: String) = 1\n\nfun a(\n    name: String,\n    code: String,\n) = 2\n")
            .hasNoLintViolations()
    }

    @Test
    fun `a member extension comes after the functions of its class, by visibility`() {
        val code = "class C {\n    private fun String.a() = 1\n\n    fun String.b() = 2\n\n    private fun c() = 3\n}\n"
        val formatted = "class C {\n    private fun c() = 3\n\n    fun String.b() = 2\n\n    private fun String.a() = 1\n}\n"
        assertThatRule(code)
            .hasLintViolation(2, 24, message("a"))
            .isFormattedAs(formatted)
    }

    @Test
    fun `a property keeps its place`() {
        val code = "class C {\n    val x = 1\n\n    fun b() {}\n\n    val y = 2\n\n    fun a() {}\n}\n"
        val formatted = "class C {\n    val x = 1\n\n    fun a() {}\n\n    val y = 2\n\n    fun b() {}\n}\n"
        assertThatRule(code)
            .hasLintViolation(4, 9, message("b"))
            .isFormattedAs(formatted)
    }

    @Test
    fun `a section comment is reported only`() {
        val code = "class C {\n    // ---- Section\n\n    fun b() {}\n\n    fun a() {}\n}\n"
        assertThatRule(code).hasLintViolationWithoutAutoCorrect(4, 9, message("b"))
    }

    @Test
    fun `abstract functions come first, then open, override and public by name`() {
        val code = (
            "abstract class C {\n    override fun c() = 3\n\n    fun a() = 1\n\n    open fun b() = 2\n\n    "
            + "abstract fun d(): Int\n}\n"
        )
        val formatted = (
            "abstract class C {\n    abstract fun d(): Int\n\n    fun a() = 1\n\n    open fun b() = 2\n\n    "
            + "override fun c() = 3\n}\n"
        )
        assertThatRule(code)
            .hasLintViolation(2, 18, message("c"))
            .isFormattedAs(formatted)
    }

    @Test
    fun `extensions of a file are left to declaration-order`() {
        assertThatRule("fun String.b() = 1\n\nfun a() = 2\n").hasNoLintViolations()
    }

    @Test
    fun `functions of a class are sorted with their doc and annotations`() {
        val code = (
            "class C {\n    /** Bee. */\n    @Deprecated(\"x\")\n    private fun b() = 2\n\n    override fun a() = "
            + "1\n}\n"
        )
        val formatted = (
            "class C {\n    override fun a() = 1\n\n    /** Bee. */\n    @Deprecated(\"x\")\n    private fun b() = "
            + "2\n}\n"
        )
        assertThatRule(code)
            .hasLintViolation(4, 17, message("b"))
            .isFormattedAs(formatted)
    }

    @Test
    fun `functions of a file are sorted`() {
        assertThatRule("fun b() {}\n\nfun a() {}\n")
            .hasLintViolation(1, 5, message("b"))
            .isFormattedAs("fun a() {}\n\nfun b() {}\n")
    }

    @Test
    fun `functions on the same line are not moved`() {
        assertThatRule("interface F { fun h(); fun g() }\n").hasLintViolationWithoutAutoCorrect(1, 19, message("h"))
    }

    @Test
    fun `internal comes between public and protected`() {
        val code = (
            "open class C {\n    private fun a() = 1\n\n    protected fun b() = 2\n\n    internal fun c() = 3\n\n   "
            + " fun d() = 4\n}\n"
        )
        val formatted = (
            "open class C {\n    fun d() = 4\n\n    internal fun c() = 3\n\n    protected fun b() = 2\n\n    "
            + "private fun a() = 1\n}\n"
        )
        assertThatRule(code)
            .hasLintViolation(2, 17, message("a"))
            .isFormattedAs(formatted)
    }

    @Test
    fun `local functions are not checked`() {
        assertThatRule("fun f() {\n    fun b() {}\n    fun a() {}\n}\n").hasNoLintViolations()
    }

    @Test
    fun `names are sorted without case`() {
        assertThatRule("fun apply() = 1\n\nfun Zoom() = 2\n").hasNoLintViolations()
    }

    @Test
    fun `overloads are sorted by their parameters`() {
        val code = "fun a(path: String) {}\n\nfun a(file: File) {}\n"
        val formatted = "fun a(file: File) {}\n\nfun a(path: String) {}\n"
        assertThatRule(code)
            .hasLintViolation(1, 5, message("a"))
            .isFormattedAs(formatted)
    }

    @Test
    fun `public functions come before private ones`() {
        val code = "class C {\n    private fun a() = 1\n\n    fun b() = 2\n}\n"
        val formatted = "class C {\n    fun b() = 2\n\n    private fun a() = 1\n}\n"
        assertThatRule(code)
            .hasLintViolation(2, 17, message("a"))
            .isFormattedAs(formatted)
    }

    @Test
    fun `test names in backticks are sorted by their text`() {
        val code = "class T {\n    fun `b test`() {}\n\n    fun `a test`() {}\n}\n"
        val formatted = "class T {\n    fun `a test`() {}\n\n    fun `b test`() {}\n}\n"
        assertThatRule(code)
            .hasLintViolation(2, 9, message("b test"))
            .isFormattedAs(formatted)
    }

    private fun message(name: String): String {
        return "The function '$name' is not in order: abstract, public, internal, protected, private, each by name"
    }
}
