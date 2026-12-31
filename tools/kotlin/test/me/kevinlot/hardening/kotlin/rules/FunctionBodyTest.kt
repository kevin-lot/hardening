package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.parse
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test

class FunctionBodyTest {
    private val message = "A function with a name has a block with a `return`, not a body after a `=`"

    @Test
    fun `a body on more lines moves with its block`() {
        assertFixed(
            "class A {\n    fun f(): Int {\n        return g(\n            1,\n        )\n    }\n}\n",
            "class A {\n    fun f(): Int =\n        g(\n            1,\n        )\n}\n",
        )
        val raw = "\"\"\"\n  a\n\"\"\""
        assertFixed(
            "fun f(): String {\n    return $raw\n}\n",
            "fun f(): String = $raw\n",
        )
    }

    @Test
    fun `a body that starts with an annotation has parentheses`() {
        assertFixed(
            "fun f(): Int {\n    return (@Suppress(\"b\") g())\n}\n",
            "fun f(): Int = @Suppress(\"b\") g()\n",
        )
    }

    @Test
    fun `a callback stays`() {
        assertStays("val a = b.map { it.c }\n")
        assertStays("val a = b.map { c ->\n    val d = c.d\n    d.e\n}\n")
        assertStays("val a = b.map(fun(c: C): D = c.d)\n")
    }

    @Test
    fun `a comment after the body stays on its line`() {
        assertFixed(
            "fun f(): Int {\n    return 1\n} // Why.\n",
            "fun f(): Int = 1 // Why.\n",
        )
    }

    @Test
    fun `a comment before the body is reported only`() {
        val code = "fun f(): Int = // Why.\n    1\n"
        assertEquals(listOf(message), messages(code))
        assertEquals(code, fixed(code))
    }

    @Test
    fun `a function in the body of another one is fixed too`() {
        assertFixed(
            "fun f(): A {\n    return object : A {\n        override fun g(): Int {\n            return 1\n        "
            + "}\n    }\n}\n",
            "fun f(): A = object : A {\n    override fun g(): Int = 1\n}\n",
        )
    }

    @Test
    fun `a function without a type is reported only`() {
        val code = "fun f() = g()\n\nval a\n    get() = b\n"
        assertEquals(
            listOf(
                "$message (write its type first)",
                "$message (write its type first)",
            ),
            messages(code),
        )
        assertEquals(code, fixed(code))
    }

    @Test
    fun `a function without a type takes the one that the text gives`() {
        assertFixed(
            "fun f(): String {\n    return \"a\"\n}\n",
            "fun f() = \"a\"\n",
        )
        assertFixed(
            "fun f(): String {\n    return \"a\" + b\n}\n",
            "fun f()= \"a\" + b\n",
        )
        assertFixed(
            "fun f(): Boolean {\n    return a in b\n}\n",
            "fun f() = a in b\n",
        )
        assertFixed(
            "fun f(): Int {\n    return 1\n}\n",
            "fun f() = 1\n",
        )
        assertFixed(
            "fun f(): Nothing {\n    throw A()\n}\n",
            "fun f() = throw A()\n",
        )
        assertFixed(
            "override fun toString(): String {\n    return a\n}\n",
            "override fun toString() = a\n",
        )
        assertFixed(
            "val a: Boolean\n    get() {\n        return b == c\n    }\n",
            "val a\n    get() = b == c\n",
        )
    }

    @Test
    fun `a function without a value has no return`() {
        assertFixed(
            "fun f(): Unit {\n    g()\n}\n",
            "fun f(): Unit = g()\n",
        )
        assertFixed(
            "fun f(): Nothing {\n    error(\"a\")\n}\n",
            "fun f(): Nothing = error(\"a\")\n",
        )
        assertFixed(
            "@Test\nfun f() {\n    g()\n}\n",
            "@Test\nfun f() = g()\n",
        )
        assertFixed(
            "fun f(): Int {\n    throw A()\n}\n",
            "fun f(): Int = throw A()\n",
        )
        assertFixed("fun f() {}\n", "fun f() = Unit\n")
        assertFixed(
            "fun f(): Unit {\n    return if (a) g() else h()\n}\n",
            "fun f(): Unit = if (a) g() else h()\n",
        )
    }

    @Test
    fun `a getter and a setter have a block`() {
        assertFixed(
            "val a: Int\n    get() {\n        return b\n    }\n",
            "val a: Int\n    get() = b\n",
        )
        assertFixed(
            "var a: Int\n    get() {\n        return b\n    }\n    set(v) {\n        c(v)\n    }\n",
            "var a: Int\n    get() = b\n    set(v) = c(v)\n",
        )
    }

    @Test
    fun `a method with a block stays`() {
        assertStays("fun f(): Int {\n    return 1\n}\n")
        assertStays("abstract class A {\n    abstract fun f(): Int\n}\n")
        assertStays("val a = 1\n")
    }

    @Test
    fun `a suppressed function stays`() {
        assertStays("@Suppress(\"hardening:function_body\")\nfun f(): Int = 1\n")
    }

    private fun assertFixed(
        expected: String,
        code: String,
    ) {
        assertEquals(expected, fixed(code))
        assertEquals(emptyList<String>(), messages(expected))
    }

    private fun assertStays(code: String) {
        assertEquals(emptyList<String>(), messages(code))
        assertEquals(code, fixed(code))
    }

    private fun fixed(code: String): String {
        return FunctionBody().run(parse("Test.kt", code), fix = true)
    }

    private fun messages(code: String): List<String> {
        val rule = FunctionBody()
        rule.run(parse("Test.kt", code), fix = false)
        return rule
            .findings
            .map { it.message }
    }
}
