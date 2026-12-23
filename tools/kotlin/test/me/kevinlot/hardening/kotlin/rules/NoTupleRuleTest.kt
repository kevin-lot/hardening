package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.assertThatRule
import org.junit.jupiter.api.Test
import org.junit.jupiter.params.ParameterizedTest
import org.junit.jupiter.params.provider.CsvSource
import org.junit.jupiter.params.provider.ValueSource

class NoTupleRuleTest {
    private val assertThatRule = assertThatRule { NoTupleRule() }

    @ParameterizedTest
    @ValueSource(
        strings = [
            "fun f() = mapOf(\"a\" to 1)",
            "fun f() { val (a, b) = 1 to 2 }",
            "fun f() { g(1 to 2) }",
            "fun f() = if (a) g(1 to 2) else 3",
            "fun f(size: Size): List<Size> = listOf(size)",
            "data class Size(val height: Int, val width: Int)",
            "import kotlin.Pair",
            "val x: Any = 1 to 2",
        ],
    )
    fun `a data class, and a pair without a written type, are permitted`(code: String) {
        assertThatRule("$code\n").hasNoLintViolations()
    }

    @ParameterizedTest
    @CsvSource(
        delimiter = '|',
        value = [
            "fun f(): Pair<Int, Int> = g()|10|Pair",
            "fun f(x: List<Pair<Int, Int>>) = 1|15|Pair",
            "fun f(x: Triple<Int, Int, Int>?) = 1|10|Triple",
            "fun f(x: (Pair<Int, Int>) -> Unit) = 1|11|Pair",
            "fun f() = g<Pair<Int, Int>>()|13|Pair",
            "fun f() = Pair(1, 2)|11|Pair",
            "fun f() { val x: kotlin.Pair<Int, Int> = g() }|18|Pair",
            "class C(val x: Pair<Int, Int>)|16|Pair",
            "typealias Size = Pair<Int, Int>|18|Pair",
            "fun f() = 1 to 2|13|to",
            "fun f() = (1 to 2)|14|to",
            "fun f() = 1.to(2)|13|to",
            "fun f() = if (a) 1 to 2 else 3 to 4|20|to",
            "fun f() = if (a) { b } else { 3 to 4 }|33|to",
            "fun f() = when (a) { 1 -> 1 to 2; else -> b }|29|to",
            "fun f() = a ?: (1 to 2)|19|to",
            "fun f() = try { a } catch (e: E) { 1 to 2 }|38|to",
            "val x = 1 to 2|11|to",
            "val x get() = 1 to 2|17|to",
        ],
    )
    fun `a pair in the code is reported`(
        code: String,
        column: Int,
        name: String,
    ) {
        assertThatRule("$code\n").hasLintViolationWithoutAutoCorrect(1, column, message(name))
    }

    @Test
    fun `the body of an override is checked`() {
        val code = "class C : I {\n    override fun f() {\n        g<Pair<Int, Int>>()\n    }\n}\n"
        assertThatRule(code).hasLintViolationWithoutAutoCorrect(3, 11, message("Pair"))
    }

    @Test
    fun `the signature of an override is permitted`() {
        val code = (
            "class C(override val y: Pair<Int, Int>) : I {\n    override val x: Pair<Int, Int> get() = y\n\n"
            + "    override val z = 1 to 2\n\n"
            + "    override fun f(x: List<Pair<Int, Int>>): Pair<Int, Int> = x.first()\n}\n"
        )
        assertThatRule(code).hasNoLintViolations()
    }

    private fun message(name: String): String {
        return "`$name`: a group of values without a name: write a data class with a name for each field"
    }
}
