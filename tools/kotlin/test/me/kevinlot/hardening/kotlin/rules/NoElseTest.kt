package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.Finding
import me.kevinlot.hardening.kotlin.Position
import me.kevinlot.hardening.kotlin.linePosition
import me.kevinlot.hardening.kotlin.parse
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Test

class NoElseTest {
    private val message = "No `else` after an `if` statement: leave early in the `if` branch, then the main path"

    @Test
    fun `a comment between the branches stays`() {
        val code = (
            "fun f(a: Boolean) {\n    if (a) {\n        return\n    } // a is the fast path\n    else {\n        "
            + "print(1)\n    }\n}\n"
        )
        assertEquals(
            "fun f(a: Boolean) {\n    if (a) {\n        return\n    }\n    // a is the fast path\n    print(1)\n}\n",
            fixed(code),
        )
    }

    @Test
    fun `a comment on the line of the brace keeps the indent`() {
        val code = "fun f(a: Boolean) {\n    if (a) return else { // why\n        print(1)\n    }\n}\n"
        assertEquals(
            "fun f(a: Boolean) {\n    if (a) return\n    // why\n    print(1)\n}\n",
            fixed(code),
        )
    }

    @Test
    fun `a nested else is dropped with the outer one`() {
        val code = (
            "fun f(a: Boolean, b: Boolean) {\n    if (a) {\n        return\n    } else {\n"
            + "        if (b) {\n            return\n        } else {\n            print(1)\n        }\n    }\n}\n"
        )
        val formatted = (
            "fun f(a: Boolean, b: Boolean) {\n    if (a) {\n        return\n    }\n"
            + "    if (b) {\n        return\n    }\n    print(1)\n}\n"
        )
        assertEquals(2, lint(code).size)
        assertEquals(formatted, fixed(code))
    }

    @Test
    fun `a raw string in the else keeps its text`() {
        val code = (
            "fun f(a: Boolean) {\n    if (a) return else {\n        val s = \"\"\"\n    keep  \n\"\"\"\n        "
            + "print(s)\n    }\n}\n"
        )
        val fixed = fixed(code).orEmpty()
        assertEquals(true, "\n    keep  \n" in fixed, fixed)
    }

    @Test
    fun `an else after a branch that does not leave is reported only`() {
        val code = "fun f(a: Boolean) {\n    if (a) print(1) else print(2)\n}\n"
        val findings = lint(code)
        assertEquals(
            listOf("$message (the `if` branch does not leave: restructure it)"),
            findings.map { it.message },
        )
        assertEquals(
            Position(column = 21, line = 2),
            linePosition(code, findings.single().offset),
        )
        assertNull(fixed(code))
    }

    @Test
    fun `an else after a branch that returns is dropped`() {
        val code = (
            "fun f(a: Boolean) {\n    if (a) {\n        print(1)\n        return\n"
            + "    } else {\n        print(2)\n        print(3)\n    }\n}\n"
        )
        val formatted = (
            "fun f(a: Boolean) {\n    if (a) {\n        print(1)\n        return\n    }\n    print(2)\n    "
            + "print(3)\n}\n"
        )
        val findings = lint(code)
        assertEquals(
            listOf(message),
            findings.map { it.message },
        )
        assertEquals(
            Position(column = 7, line = 5),
            linePosition(code, findings.single().offset),
        )
        assertEquals(formatted, fixed(code))
    }

    @Test
    fun `an else if after a branch that continues becomes the next if`() {
        val code = "fun f() {\n    for (x in xs) {\n        if (x > 0) continue else if (x < 0) print(x)\n    }\n}\n"
        val formatted = "fun f() {\n    for (x in xs) {\n        if (x > 0) continue\n        if (x < 0) print(x)\n    }\n}\n"
        assertEquals(1, lint(code).size)
        assertEquals(formatted, fixed(code))
    }

    @Test
    fun `an empty else is dropped`() {
        val code = "fun f(a: Boolean) {\n    if (a) return else {}\n    print(1)\n}\n"
        assertEquals(
            "fun f(a: Boolean) {\n    if (a) return\n    print(1)\n}\n",
            fixed(code),
        )
    }

    @Test
    fun `an if at the end of a statement branch is reported`() {
        val code = (
            "fun f(a: Boolean, b: Int) {\n    when (b) {\n        1 -> {\n"
            + "            if (a) return else print(1)\n        }\n    }\n}\n"
        )
        assertEquals(1, lint(code).size)
    }

    @Test
    fun `an if in a loop of a lambda is reported`() {
        val code = "val f = { xs: List<Int> ->\n    for (x in xs) {\n        if (x > 0) continue else print(x)\n    }\n}\n"
        assertEquals(1, lint(code).size)
    }

    @Test
    fun `an if that gives the value of a branch keeps its else`() {
        val tryCode = (
            "fun f(a: Boolean) {\n    val x = try {\n        if (a) 1 else 2\n"
            + "    } catch (e: Exception) {\n        0\n    }\n    print(x)\n}\n"
        )
        val whenCode = "fun f(a: Boolean, b: Int) = when (b) {\n    1 -> {\n        if (a) 1 else 2\n    }\n    else -> 0\n}\n"
        val ifCode = (
            "fun f(a: Boolean, b: Boolean) {\n    val x = if (b) {\n        if (a) 1 else 2\n    } else 3\n    "
            + "print(x)\n}\n"
        )
        assertEquals(0, lint(tryCode).size)
        assertEquals(0, lint(whenCode).size)
        assertEquals(0, lint(ifCode).size)
    }

    @Test
    fun `an if used as a value keeps its else`() {
        assertEquals(
            0,
            lint("fun f(a: Boolean) {\n    val x = if (a) 1 else 2\n    print(x)\n}\n").size,
        )
        assertEquals(
            0,
            lint("val f = { a: Boolean ->\n    if (a) 1 else 2\n}\n").size,
        )
    }

    @Test
    fun `the statements after a fixed if are still checked`() {
        val code = "fun f(a: Boolean, b: Boolean) {\n    if (a) return else print(1)\n    if (b) return else print(2)\n}\n"
        val formatted = "fun f(a: Boolean, b: Boolean) {\n    if (a) return\n    print(1)\n    if (b) return\n    print(2)\n}\n"
        assertEquals(2, lint(code).size)
        assertEquals(formatted, fixed(code))
    }

    /** The text that the fix writes, or null when the rule changes nothing. */
    private fun fixed(code: String): String? {
        return NoElse()
            .run(parse("Test.kt", code), fix = true)
            .takeIf { it != code }
    }

    private fun lint(code: String): List<Finding> {
        val rule = NoElse()
        rule.run(parse("Test.kt", code), fix = false)
        return rule.findings
    }
}
