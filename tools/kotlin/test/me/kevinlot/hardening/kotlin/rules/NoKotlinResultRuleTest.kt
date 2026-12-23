package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.assertThatRule
import org.junit.jupiter.params.ParameterizedTest
import org.junit.jupiter.params.provider.CsvSource
import org.junit.jupiter.params.provider.ValueSource

private const val MESSAGE = "`Result`: its failure is any `Throwable`: write the `Outcome` of the project"

class NoKotlinResultRuleTest {
    private val assertThatRule = assertThatRule { NoKotlinResultRule() }

    @ParameterizedTest
    @ValueSource(
        strings = [
            "fun f(): Outcome<Int, FeedFailure> = g()",
            "fun f(): Result = g()",
            "fun f(): Query.Result<Int> = g()",
            "fun f(): Result<Int, FeedFailure> = g()",
            "fun f() = Result.of(1)",
        ],
    )
    fun `another result is permitted`(code: String) {
        assertThatRule("$code\n").hasNoLintViolations()
    }

    @ParameterizedTest
    @CsvSource(
        "fun f(): Result<Int> = g(), 10",
        "fun f(): kotlin.Result<Int>? = g(), 10",
        "fun f(a: List<Result<Int>>) = g(), 15",
        "fun f() = Result.success(1), 11",
        "fun f() = kotlin.Result.failure<Int>(e), 11",
    )
    fun `the result of Kotlin is reported`(
        code: String,
        column: Int,
    ) {
        assertThatRule("$code\n").hasLintViolationWithoutAutoCorrect(1, column, MESSAGE)
    }
}
