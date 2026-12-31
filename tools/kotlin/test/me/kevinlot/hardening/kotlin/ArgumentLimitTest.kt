package me.kevinlot.hardening.kotlin

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test

private val WIDTH = LineWidth(120)

class ArgumentLimitTest {
    @Test
    fun `40 characters stay on one line, and 41 do not`() {
        val name = "a".repeat(19)
        assertStays("val a = f($name, $name)\n")
        assertLayout(
            "val a = f(\n    ${name}a,\n    $name,\n)\n",
            "val a = f(${name}a, $name)\n",
        )
        assertLayout(
            "val a = f($name, $name)\n",
            "val a = f(\n    $name,\n    $name,\n)\n",
        )
    }

    @Test
    fun `a call in a call has its arguments on their lines`() {
        val name = "a".repeat(20)
        val expected = "val a = f(g(\n    $name,\n    $name,\n))\n"
        assertLayout(expected, "val a = f(g($name, $name))\n")
        assertLayout(
            expected,
            "val a = f(\n    g($name, $name),\n)\n",
        )
        assertLayout(
            expected,
            "val a = f(\n    g(\n        $name,\n        $name,\n    ),\n)\n",
        )
        assertLayout(
            "val a = f(B.g(\n    $name$name,\n))\n",
            "val a = f(B.g($name$name))\n",
        )
        assertLayout(
            "val a = f(g(h(\n    $name$name,\n)))\n",
            "val a = f(g(h($name$name)))\n",
        )
        assertStays("val a = f(g(h($name)))\n")
    }

    @Test
    fun `a callback counts as an argument`() {
        val block = "{ count ->\n    send(count)\n    logTheEndOfIt(count)\n}\n"
        assertLayout(
            "retry(\n    three,\n) $block",
            "retry(three) $block",
        )
        assertStays("retry(0) { a, b -> a + b }\n")
        assertStays("retry $block")
        assertStays("retry() $block")
    }

    @Test
    fun `a comment around the inner call keeps the lines`() {
        val name = "a".repeat(20)
        assertStays("val a = f(\n    // Why.\n    g(\n        $name,\n        $name,\n    ),\n)\n")
    }

    @Test
    fun `an annotation and a call in a string stay`() {
        val name = "a".repeat(30)
        assertStays("@A($name, $name)\nval a = 1\n")
        assertStays("val a = \"\${f($name, $name)}\"\n")
    }

    @Test
    fun `an only argument that is not a call stays`() {
        val name = "a".repeat(50)
        assertStays("val a = f(\"$name\")\n")
        assertStays("val a = f($name)\n")
        assertStays("val a = f(b.$name().c(\"d\"))\n")
        assertStays("val a = f(g { $name })\n")
    }

    private fun assertLayout(
        expected: String,
        code: String,
    ) {
        assertEquals(expected, layout(code, WIDTH))
        assertStays(expected)
    }

    private fun assertStays(code: String) {
        assertEquals(code, layout(code, WIDTH))
    }
}
