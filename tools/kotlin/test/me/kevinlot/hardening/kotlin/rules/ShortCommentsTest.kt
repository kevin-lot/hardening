package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.LineWidth
import me.kevinlot.hardening.kotlin.parse
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test

class ShortCommentsTest {
    @Test
    fun `a block comment of three lines`() {
        assertReported(
            "/* One.\n   Two.\n   Three. */\nval x = 1\n",
            lines(3),
        )
    }

    @Test
    fun `a code block does not count`() {
        assertStays("/**\n * Adds one:\n * ```\n * val two = f(1)\n * ```\n */\nfun f(x: Int) = x + 1\n")
    }

    @Test
    fun `a code block over the width stays`() {
        assertStays("/**\n * Adds one:\n * ```\n * val two = f(1) + f(2) + f(3) + f(4)\n * ```\n */\nval x = 1\n")
    }

    @Test
    fun `a comment after a code is for the rule line-width`() {
        assertStays("val x = 1 // one two three four five six seven eight\n")
    }

    @Test
    fun `a cut before a sign that has a meaning is only reported`() {
        assertReported(
            "/** One two three four five six seven\n * - eight\n */\nval x = 1\n",
            width(37),
        )
        assertReported(
            "// One two three four five sixes ab - seven eight\nval x = 1\n",
            width(49),
        )
        assertReported(
            "// - One two three four five six seven\nval x = 1\n",
            width(38),
        )
    }

    @Test
    fun `a directive does not count`() {
        assertStays("// One.\n// Two.\n// noinspection unused, with a reason that is long\nval x = 1\n")
    }

    @Test
    fun `a directive of jbang does not count`() {
        assertStays("///usr/bin/env jbang \"$0\"\n//KOTLIN 2.4.21\n//DEPS a:b:1\n// One.\nval x = 1\n")
    }

    @Test
    fun `a directive stays after the cut`() {
        assertFixed(
            "// One two three four five six\n// seven\n// hardening-rule: no-else\nval x = 1\n",
            "// One two three four five six seven\n// hardening-rule: no-else\nval x = 1\n",
        )
    }

    @Test
    fun `a doc comment of one line gets its own lines`() {
        assertFixed(
            "class A {\n    /**\n     * One two three four five six\n     * seven\n     */\n    val x = 1\n}\n",
            "class A {\n    /** One two three four five six seven */\n    val x = 1\n}\n",
        )
    }

    @Test
    fun `a doc comment of three lines`() {
        assertReported(
            "/**\n * One.\n * Two.\n * Three.\n */\nval x = 1\n",
            lines(3),
        )
    }

    @Test
    fun `a doc comment of two lines is cut again`() {
        assertFixed(
            "/**\n * One two three four five six\n * seven eight nine\n */\nval x = 1\n",
            "/**\n * One two three four five six seven\n * eight nine\n */\nval x = 1\n",
        )
    }

    @Test
    fun `a line that does not fit in two lines is only reported`() {
        val comment = "// " + "abcd ".repeat(13).trim()
        assertReported(
            "$comment\nval x = 1\n",
            width(comment.length),
        )
    }

    @Test
    fun `a link that is too long for one line stays`() {
        assertStays("// See https://example.com/a/long/path/to/the/docs for the reason.\nval x = 1\n")
    }

    @Test
    fun `a marker of the tool index does not count`() {
        assertStays("// One.\n// Two.\n// hardening-rule: no-else\nval x = 1\n")
    }

    @Test
    fun `a rule turned off with Suppress does not cut`() {
        assertStays("@Suppress(\"short_comments\")\nfun f() {\n    // One two three four five six seven\n    g()\n}\n")
    }

    @Test
    fun `comments at the end of three lines of code`() {
        assertStays("val a = 1 // One.\nval b = 2 // Two.\nval c = 3 // Three.\n")
    }

    @Test
    fun `line comments of three lines`() {
        assertReported(
            "fun f() {\n    // One.\n    // Two.\n    // Three.\n    g()\n}\n",
            lines(3),
        )
    }

    @Test
    fun `two lines, and a comment apart`() {
        assertStays("/**\n * One.\n * Two.\n */\nfun f() {\n    // One.\n    // Two.\n    g()\n    // Three, apart.\n}\n")
    }

    private fun assertFixed(
        expected: String,
        code: String,
    ) {
        assertEquals(expected, fixed(code))
        assertStays(expected)
    }

    private fun assertReported(
        code: String,
        message: String,
    ) {
        assertEquals(listOf(message), messages(code))
        assertEquals(code, fixed(code))
    }

    private fun assertStays(code: String) {
        assertEquals(emptyList<String>(), messages(code))
        assertEquals(code, fixed(code))
    }

    private fun fixed(code: String): String {
        return ShortComments(LineWidth(35)).run(parse("Test.kt", code), fix = true)
    }

    private fun lines(lines: Int): String {
        return "This comment has $lines lines; the most is 2"
    }

    private fun messages(code: String): List<String> {
        val rule = ShortComments(LineWidth(35))
        rule.run(parse("Test.kt", code), fix = false)
        return rule
            .findings
            .map { it.message }
    }

    private fun width(length: Int): String {
        return "This comment has a line of $length characters; the most is 35"
    }
}
