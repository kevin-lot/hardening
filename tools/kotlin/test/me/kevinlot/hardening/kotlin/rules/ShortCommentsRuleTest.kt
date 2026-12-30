package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.assertThatRule
import org.junit.jupiter.api.Test

class ShortCommentsRuleTest {
    private val assertThatRule = assertThatRule { ShortCommentsRule() }

    @Test
    fun `a block comment of three lines`() {
        assertThatRule("/* One.\n   Two.\n   Three. */\nval x = 1\n").hasLintViolationWithoutAutoCorrect(1, 1, message(3))
    }

    @Test
    fun `a code block does not count`() {
        assertThatRule("/**\n * Adds one:\n * ```\n * val two = f(1)\n * ```\n */\nfun f(x: Int) = x + 1\n").hasNoLintViolations()
    }

    @Test
    fun `a directive does not count`() {
        assertThatRule("// One.\n// Two.\n// noinspection unused\nval x = 1\n").hasNoLintViolations()
    }

    @Test
    fun `a directive of jbang does not count`() {
        assertThatRule("///usr/bin/env jbang \"$0\"\n//KOTLIN 2.4.21\n//DEPS a:b:1\n// One.\nval x = 1\n").hasNoLintViolations()
    }

    @Test
    fun `a doc comment of three lines`() {
        assertThatRule("/**\n * One.\n * Two.\n * Three.\n */\nval x = 1\n").hasLintViolationWithoutAutoCorrect(1, 1, message(3))
    }

    @Test
    fun `a marker of the tool index does not count`() {
        assertThatRule("// One.\n// Two.\n// hardening-rule: no-else\nval x = 1\n").hasNoLintViolations()
    }

    @Test
    fun `comments at the end of three lines of code`() {
        assertThatRule("val a = 1 // One.\nval b = 2 // Two.\nval c = 3 // Three.\n").hasNoLintViolations()
    }

    @Test
    fun `line comments of three lines`() {
        assertThatRule("fun f() {\n    // One.\n    // Two.\n    // Three.\n    g()\n}\n")
            .hasLintViolationWithoutAutoCorrect(2, 5, message(3))
    }

    @Test
    fun `two lines, and a comment apart`() {
        val code = "/**\n * One.\n * Two.\n */\nfun f() {\n    // One.\n    // Two.\n    g()\n    // Three, apart.\n}\n"
        assertThatRule(code).hasNoLintViolations()
    }

    private fun message(lines: Int): String {
        return "This comment has $lines lines; the most is 2"
    }
}
