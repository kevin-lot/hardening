package me.kevinlot.hardening.ktlint.rules

import com.pinterest.ktlint.test.KtLintAssertThat.Companion.assertThatRule
import org.junit.jupiter.api.Test

class DeclarationOrderRuleTest {
    private companion object {
        const val COMPANION_MESSAGE = "The companion object is not the first declaration of its class"
        const val FUNCTION_MESSAGE = "The function 'f' comes after a class: the functions of a file come first"
    }

    private val assertThatRule = assertThatRule { DeclarationOrderRule() }

    @Test
    fun `a companion object after the entries of an enum is first`() {
        assertThatRule("enum class E {\n    A,\n    B,\n    ;\n\n    companion object\n\n    fun f() = 1\n}\n").hasNoLintViolations()
    }

    @Test
    fun `a function after a class moves before it with its comments`() {
        val code = "val x = 1\n\n/** C. */\nclass C\n\n// Why f.\nfun f() = 1\n"
        val formatted = "val x = 1\n\n// Why f.\nfun f() = 1\n\n/** C. */\nclass C\n"
        assertThatRule(code).hasLintViolation(7, 5, FUNCTION_MESSAGE).isFormattedAs(formatted)
    }

    @Test
    fun `functions before the classes are in order`() {
        assertThatRule("fun f() = 1\n\nclass C {\n    fun g() = 2\n}\n\nobject O\n").hasNoLintViolations()
    }

    @Test
    fun `the companion object moves to the top of its class`() {
        val code =
            "class C {\n    val x = 1\n\n    fun f() = x\n\n    /** Shared. */\n    companion object {\n        const val Y = 2\n    }\n}\n"
        val formatted =
            "class C {\n    /** Shared. */\n    companion object {\n        const val Y = 2\n    }\n\n    val x = 1\n\n    fun f() = x\n}\n"
        assertThatRule(code).hasLintViolation(6, 5, COMPANION_MESSAGE).isFormattedAs(formatted)
    }
}
