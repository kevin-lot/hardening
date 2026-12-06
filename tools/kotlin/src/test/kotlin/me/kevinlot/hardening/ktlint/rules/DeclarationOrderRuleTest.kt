package me.kevinlot.hardening.ktlint.rules

import com.pinterest.ktlint.test.KtLintAssertThat.Companion.assertThatRule
import org.junit.jupiter.api.Test

class DeclarationOrderRuleTest {
    private companion object {
        const val CLASS_ORDER = "companion object, properties, constructors, functions, classes, extensions"
        const val FILE_ORDER = "properties, type aliases, functions, classes, extensions"

        fun message(
            name: String,
            order: String,
        ): String = "The declaration '$name' is not in its place: $order"
    }

    private val assertThatRule = assertThatRule { DeclarationOrderRule() }

    @Test
    fun `a class body in order`() {
        val code =
            "class C(val a: Int) {\n    companion object\n\n    val x = 1\n\n    init {}\n\n    constructor() : this(0)\n\n" +
                "    fun f() = x\n\n    class A\n\n    class B\n\n    fun Int.g() = 2\n}\n"
        assertThatRule(code).hasNoLintViolations()
    }

    @Test
    fun `a companion object after the entries of an enum is first`() {
        assertThatRule("enum class E {\n    A,\n    B,\n    ;\n\n    companion object\n\n    fun f() = 1\n}\n").hasNoLintViolations()
    }

    @Test
    fun `a file in order`() {
        val code =
            "const val B = 1\n\nval a = 2\n\ntypealias Id = Int\n\nfun f() = 1\n\nclass A\n\nobject B\n\nfun Int.g() = 2\n\nfun String.f() = 3\n"
        assertThatRule(code).hasNoLintViolations()
    }

    @Test
    fun `a function after a class moves before it with its comments`() {
        val code = "val x = 1\n\n/** C. */\nclass C\n\n// Why f.\nfun f() = 1\n"
        val formatted = "val x = 1\n\n// Why f.\nfun f() = 1\n\n/** C. */\nclass C\n"
        assertThatRule(code).hasLintViolation(4, 7, message("C", FILE_ORDER)).isFormattedAs(formatted)
    }

    @Test
    fun `classes are sorted by name`() {
        assertThatRule("class B\n\nclass A\n").hasLintViolation(1, 7, message("B", FILE_ORDER)).isFormattedAs("class A\n\nclass B\n")
    }

    @Test
    fun `extensions are sorted by type, then by name`() {
        val code = "fun String.a() = 1\n\nfun Int.b() = 2\n"
        val formatted = "fun Int.b() = 2\n\nfun String.a() = 1\n"
        assertThatRule(code).hasLintViolation(1, 12, message("a", FILE_ORDER)).isFormattedAs(formatted)
    }

    @Test
    fun `properties keep their order`() {
        assertThatRule("val b = 1\n\nval a = b\n").hasNoLintViolations()
    }

    @Test
    fun `the companion object moves to the top of its class`() {
        val code =
            "class C {\n    val x = 1\n\n    fun f() = x\n\n    /** Shared. */\n    companion object {\n        const val Y = 2\n    }\n}\n"
        val formatted =
            "class C {\n    /** Shared. */\n    companion object {\n        const val Y = 2\n    }\n\n    val x = 1\n\n    fun f() = x\n}\n"
        assertThatRule(code).hasLintViolation(2, 9, message("x", CLASS_ORDER)).isFormattedAs(formatted)
    }
}
