package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.LineWidth
import me.kevinlot.hardening.kotlin.assertThatRule
import me.kevinlot.hardening.kotlin.findings
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test
import org.junit.jupiter.params.ParameterizedTest
import org.junit.jupiter.params.provider.CsvSource
import org.junit.jupiter.params.provider.ValueSource

private const val MESSAGE = "the caller cannot see this failure: return an `Outcome`, or write `error()` or `check()` for a bug"

class NoThrowRuleTest {
    private val assertThatRule = assertThatRule { NoThrowRule() }

    @ParameterizedTest
    @ValueSource(strings = ["fun f() = error(\"a\")", "fun f(a: Int) { require(a > 0) }", "fun f() = Outcome.Err(NotFound)"])
    fun `a bug and an outcome are permitted`(code: String) {
        assertThatRule("$code\n").hasNoLintViolations()
    }

    @Test
    fun `a suppressed throw, that an interface asks for, is permitted`() {
        assertThatRule("@Suppress(\"hardening:no_throw\")\nfun f() { throw IOException() }\n").hasNoLintViolations()
    }

    @ParameterizedTest
    @CsvSource(
        "/p/src/main/kotlin/A.kt, 1",
        "/p/src/latest/kotlin/A.kt, 1",
        "/p/src/main/kotlin/me/test/A.kt, 1",
        "/test/p/src/main/kotlin/A.kt, 1",
        "/p/src/test/kotlin/A.kt, 0",
        "/p/src/androidTest/kotlin/A.kt, 0",
        "/p/src/testDebug/kotlin/A.kt, 0",
        "/p/src/androidTestDebug/kotlin/A.kt, 0",
        "/p/src/test/java/A.kt, 0",
        "/p/src/testFixtures/kotlin/A.kt, 0",
        "/p/test/A.kt, 0",
        "test/A.kt, 0",
    )
    fun `a test can throw`(
        path: String,
        count: Int,
    ) {
        assertEquals(
            count,
            findings(
                path,
                "fun f() { throw IOException() }\n",
                LineWidth.NONE,
            ).size,
        )
    }

    @ParameterizedTest
    @CsvSource(
        "fun f() { throw IOException() }, 11, throw",
        "fun f() = a ?: throw IllegalStateException(), 16, throw",
        "fun f() { try { g() } catch (e: IOException) { throw e } }, 48, throw",
        "fun f() = future.completeExceptionally(e), 18, completeExceptionally",
        "fun f() = next.resumeWithException(e), 16, resumeWithException",
    )
    fun `a throw is reported`(
        code: String,
        column: Int,
        name: String,
    ) {
        assertThatRule("$code\n").hasLintViolationWithoutAutoCorrect(1, column, "`$name`: $MESSAGE")
    }
}
