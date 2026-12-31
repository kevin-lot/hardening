package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.LineWidth
import me.kevinlot.hardening.kotlin.assertThatRule
import org.junit.jupiter.api.Test

class LineWidthRuleTest {
    private val assertThatRule = assertThatRule { LineWidthRule(LineWidth(20)) }

    @Test
    fun `a comment after a code`() {
        assertThatRule("val x = 1 // the first one\n").hasLintViolationWithoutAutoCorrect(1, 1, message(26))
    }

    @Test
    fun `a comment on its own line is for the rule short-comments`() {
        assertThatRule("// One two three four five\nval x = 1\n").hasNoLintViolations()
    }

    @Test
    fun `a line of code over the width`() {
        assertThatRule("fun f() {\n    return first.second.third\n}\n")
            .hasLintViolationWithoutAutoCorrect(2, 5, message(29))
    }

    @Test
    fun `a line of the width`() {
        assertThatRule("val first = second12\n").hasNoLintViolations()
    }

    @Test
    fun `a name between backticks stays`() {
        assertThatRule("fun `a name that is a text`() {}\n").hasNoLintViolations()
    }

    @Test
    fun `a text at the end of its line stays`() {
        assertThatRule("val x = \"one two three four\"\n").hasNoLintViolations()
        assertThatRule("val x = f(\"one two three\"),\n").hasNoLintViolations()
        assertThatRule("val x = \"\"\"\none two three four five\n\"\"\"\n").hasNoLintViolations()
    }

    @Test
    fun `a text before a code`() {
        val code = "val x = \"one\".second.third\n"
        assertThatRule(code).hasLintViolationWithoutAutoCorrect(1, 1, message(26))
    }

    @Test
    fun `an import and a package stay`() {
        assertThatRule("package com.example.one.two\n\nimport com.example.one.two.Three\n").hasNoLintViolations()
    }

    private fun message(length: Int): String {
        return "This line has $length characters; the most is 20: give a name to a part of it"
    }
}
