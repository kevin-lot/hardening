package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.assertThatRule
import org.junit.jupiter.api.Test

class TypedIdentifierRuleTest {
    private val assertThatRule = assertThatRule { TypedIdentifierRule() }

    @Test
    fun `a constant is reported`() {
        assertThatRule("const val CHANNEL_ID: String = \"news\"\n")
            .hasLintViolationWithoutAutoCorrect(1, 11, message("CHANNEL_ID", "String"))
    }

    @Test
    fun `a function is reported`() {
        assertThatRule("fun feedId(): Long = 1\n").hasLintViolationWithoutAutoCorrect(1, 5, message("feedId", "Long"))
    }

    @Test
    fun `a local value is not checked`() {
        assertThatRule("fun f() {\n    val feedId: Int = 1\n    print(feedId)\n}\n").hasNoLintViolations()
    }

    @Test
    fun `a name that is not an identifier is accepted`() {
        assertThatRule("const val GRID: Int = 1\n").hasNoLintViolations()
        assertThatRule("fun f(\n    grid: Int,\n    isValid: String,\n) = 1\n").hasNoLintViolations()
    }

    @Test
    fun `a parameter that can be null is reported`() {
        assertThatRule("fun f(id: String?) = 1\n").hasLintViolationWithoutAutoCorrect(1, 7, message("id", "String"))
    }

    @Test
    fun `a type of the project is accepted`() {
        assertThatRule("class C(\n    val feedId: FeedId,\n)\n").hasNoLintViolations()
    }

    @Test
    fun `an override is accepted`() {
        assertThatRule("class C : A {\n    override val id: String get() = \"\"\n\n    override fun f(feedId: Int) {}\n}\n")
            .hasNoLintViolations()
    }

    @Test
    fun `the field of a class is reported`() {
        assertThatRule("class C(\n    val feedId: Int,\n)\n")
            .hasLintViolationWithoutAutoCorrect(2, 9, message("feedId", "Int"))
    }

    @Test
    fun `the field of a value class is accepted`() {
        assertThatRule("@JvmInline\nvalue class FeedId(\n    val id: Int,\n)\n").hasNoLintViolations()
    }

    private fun message(
        name: String,
        type: String,
    ): String {
        return "The identifier '$name' has the general type '$type': write a value class"
    }
}
