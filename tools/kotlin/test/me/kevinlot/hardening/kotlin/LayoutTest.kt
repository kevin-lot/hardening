package me.kevinlot.hardening.kotlin

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test

class LayoutTest {
    @Test
    fun `a blank line between statements stays`() {
        val code = "fun f() {\n    val a = 1\n\n    print(a)\n}\n"
        assertEquals(code, layout(code))
    }

    @Test
    fun `a comment line that ends a sentence stays apart`() {
        val code = "fun f() {\n    // The first step.\n    // The second step\n    print(1)\n}\n"
        assertEquals(code, layout(code))
    }

    @Test
    fun `a declaration annotation goes on its own line`() {
        val expected = "class A {\n    @Test\n    fun a() = 1\n\n    @Volatile\n    @JvmField\n    private var b = 2\n}\n"
        assertEquals(expected, layout("class A {\n    @Test fun a() = 1\n\n    @Volatile @JvmField private var b = 2\n}\n"))
        assertEquals(expected, layout(expected))
    }

    @Test
    fun `a directive stays on its line`() {
        val code = "/** Checks a rule. */\n// hardening-rule: no-else\n// hardening-rule: order-kotlin\nclass A\n"
        assertEquals(code, layout(code))
    }

    @Test
    fun `a KDoc paragraph goes on one line when it fits`() {
        val code = "/**\n * The first line\n * the second line.\n */\nfun f() = 1\n"
        assertEquals("/** The first line the second line. */\nfun f() = 1\n", layout(code))
    }

    @Test
    fun `a list on more lines goes on one line when it fits`() {
        val code = "fun f() {\n    g(\n        1,\n        2,\n    )\n}\n"
        assertEquals("fun f() {\n    g(1, 2)\n}\n", layout(code))
    }

    @Test
    fun `a list that does not fit is cut with a trailing comma`() {
        val name = "a".repeat(70)
        val code = "fun f() {\n    g($name, $name)\n}\n"
        assertEquals("fun f() {\n    g(\n        $name,\n        $name,\n    )\n}\n", layout(code))
    }

    @Test
    fun `a parameter annotation goes on its own line`() {
        val expected = "class A(\n    @Inject\n    val b: Int,\n    c: Int,\n)\n\nfun f(\n    @Suppress(\"x\")\n    a: Int,\n) = a\n"
        assertEquals(expected, layout("class A(@Inject val b: Int, c: Int)\n\nfun f(@Suppress(\"x\") a: Int) = a\n"))
        assertEquals(expected, layout(expected))
    }

    @Test
    fun `a property accessor stays on its line`() {
        val code = "class K {\n    var value: Int? = null\n        private set\n\n    val size: Int\n        get() = 1\n}\n"
        assertEquals(code, layout(code))
    }

    @Test
    fun `a type annotation stays in its line`() {
        val code = "val f: @Composable () -> Unit = {}\n"
        assertEquals(code, layout(code))
    }

    @Test
    fun `the lines of one sentence in comments are joined`() {
        val code = "fun f() {\n    // The first part\n    // and the second part.\n    print(1)\n}\n"
        assertEquals("fun f() {\n    // The first part and the second part.\n    print(1)\n}\n", layout(code))
    }

    @Test
    fun `two layouts of the same code give the same text`() {
        val one = "class A {\n    fun f(a: Int, b: Int) = listOf(a, b).map { it + 1 }.filter { it > 2 }\n}\n"
        val two =
            "class A {\n    fun f(\n        a: Int,\n        b: Int,\n    ) =\n        listOf(a, b)\n            .map {\n                it + 1\n            }\n            .filter { it > 2 }\n}\n"
        assertEquals(layout(one), layout(two))
    }
}
