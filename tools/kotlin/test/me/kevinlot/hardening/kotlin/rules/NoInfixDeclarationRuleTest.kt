package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.assertThatRule
import org.junit.jupiter.api.Test

class NoInfixDeclarationRuleTest {
    private companion object {
        const val MESSAGE = "No `infix` function: write a plain function, called as `a.f(b)`"
    }

    private val assertThatRule = assertThatRule { NoInfixDeclarationRule() }

    @Test
    fun `a call of an infix function is permitted`() {
        assertThatRule("val pair = 1 to 2\n").hasNoLintViolations()
    }

    @Test
    fun `an infix function is reported`() {
        assertThatRule("infix fun Int.plus2(other: Int) = this + other\n")
            .hasLintViolationWithoutAutoCorrect(1, 1, MESSAGE)
    }
}
