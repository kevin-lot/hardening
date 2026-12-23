package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.assertThatRule
import org.junit.jupiter.api.Test
import org.junit.jupiter.params.ParameterizedTest
import org.junit.jupiter.params.provider.ValueSource

class AliasOnlyForFunctionRuleTest {
    private val assertThatRule = assertThatRule { AliasOnlyForFunctionRule() }

    @ParameterizedTest
    @ValueSource(strings = ["() -> Unit", "(a: Int, b: Int) -> Int", "suspend () -> Unit", "String.() -> Unit", "((Int) -> Unit)?"])
    fun `an alias of a function type is permitted`(type: String) {
        assertThatRule("typealias A = $type\n").hasNoLintViolations()
    }

    @ParameterizedTest
    @ValueSource(strings = ["Int", "Map<String, Int>", "Pair<Int, Int>", "List<() -> Unit>", "Other", "String?"])
    fun `an alias of another type is reported`(type: String) {
        assertThatRule("typealias A = $type\n").hasLintViolationWithoutAutoCorrect(1, 11, message("A"))
    }

    @Test
    fun `an alias with a visibility and a type parameter is reported`() {
        assertThatRule("private typealias A<T> = List<T>\n").hasLintViolationWithoutAutoCorrect(1, 19, message("A"))
    }

    private fun message(name: String): String {
        return "The typealias '$name' does not name a function type: write a value class, or the type itself"
    }
}
