package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.assertThatRule
import org.junit.jupiter.params.ParameterizedTest
import org.junit.jupiter.params.provider.CsvSource
import org.junit.jupiter.params.provider.ValueSource

private const val MESSAGE = "it is too general, or it catches a bug: catch the exact exception that the library throws"

class CatchOnlyExceptionRuleTest {
    private val assertThatRule = assertThatRule { CatchOnlyExceptionRule() }

    @ParameterizedTest
    @CsvSource(
        "fun f() { try { g() } catch (e: Exception) { } }, 33, Exception",
        "fun f() { try { g() } catch (_: java.lang.RuntimeException) { } }, 33, RuntimeException",
        "fun f() { try { g() } catch (e: IllegalStateException) { } }, 33, IllegalStateException",
        "fun f() { try { g() } catch (e: StackOverflowError) { } }, 33, StackOverflowError",
        "fun f() { try { g() } catch (e: IOException) { } catch (e: Throwable) { } }, 60, Throwable",
        "fun f() = runCatching { g() }, 11, runCatching",
        "fun f() = a.runCatching { g() }, 13, runCatching",
        "fun f() = flow.catch { g() }, 16, catch",
        "fun f() = future.exceptionally { g() }, 18, exceptionally",
    )
    fun `a general catch, and the catch of a bug, are reported`(
        code: String,
        column: Int,
        name: String,
    ) {
        assertThatRule("$code\n").hasLintViolationWithoutAutoCorrect(1, column, "`$name`: $MESSAGE")
    }

    @ParameterizedTest
    @ValueSource(
        strings = [
            "fun f() { try { g() } catch (e: IOException) { } }",
            "fun f() { try { g() } catch (e: java.net.URISyntaxException) { } }",
            "fun f() { try { g() } finally { } }",
            "class Exception",
        ],
    )
    fun `the exact exception is permitted`(code: String) {
        assertThatRule("$code\n").hasNoLintViolations()
    }
}
