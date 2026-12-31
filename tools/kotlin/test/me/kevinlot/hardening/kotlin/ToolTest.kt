package me.kevinlot.hardening.kotlin

import java.nio.file.Files
import java.nio.file.Path
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertInstanceOf
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.io.TempDir

private val WIDTH = LineWidth(120)

class ToolTest {
    @TempDir
    lateinit var dir: Path

    @Test
    fun `a call keeps its line without the rule of the arguments`() {
        val code = "val a = f(${"a".repeat(30)}, ${"b".repeat(30)})\n"
        val layoutOnly = ActiveRules(setOf(LAYOUT))
        val fixed = fix(
            "a.kts",
            code,
            LineWidth(120),
            layoutOnly,
        )
        assertEquals(Outcome.Ok(code), fixed)
        val both = ActiveRules(setOf(LAYOUT, ONE_ARGUMENT_PER_LINE))
        val cut = "val a = f(\n    ${"a".repeat(30)},\n    ${"b".repeat(30)},\n)\n"
        assertEquals(
            Outcome.Ok(cut),
            fix("a.kts", code, LineWidth(120), both),
        )
    }

    @Test
    fun `a file in the layout and without finding has no problem`() {
        assertEquals(
            0,
            run(
                sources(file(
                    "fun f(): Int {\n    return 1\n}\n",
                )),
                write = false,
            ),
        )
    }

    @Test
    fun `a file keeps the line ends of Windows without the layout`() {
        val source = "fun b() = 1\r\n\r\nfun a() = 1\r\n"
        val path = file(source)
        val none = ActiveRules(emptySet())
        assertEquals(
            0,
            run(
                sources(path),
                active = none,
                write = false,
            ),
        )
        assertEquals(
            0,
            run(
                sources(path),
                active = none,
                write = true,
            ),
        )
        assertEquals(source, Files.readString(Path.of(path)))
        val order = ActiveRules(setOf(RuleName("sorted_functions")))
        assertEquals(
            0,
            run(
                sources(path),
                active = order,
                write = true,
            ),
        )
        assertEquals(
            "fun a() = 1\r\n\r\nfun b() = 1\r\n",
            Files.readString(Path.of(path)),
        )
        val mixed = file("fun b() = 1\n\nfun a() = 1\r\n")
        assertEquals(
            0,
            run(
                sources(mixed),
                active = order,
                write = true,
            ),
        )
        assertEquals(
            "fun a() = 1\n\nfun b() = 1\n",
            Files.readString(Path.of(mixed)),
        )
    }

    @Test
    fun `a file with the line ends of Windows gets those of Unix`() {
        val path = file("val a = 1\r\n\r\nval b = 1\r\n")
        assertEquals(1, run(sources(path), write = false))
        assertEquals(0, run(sources(path), write = true))
        assertEquals(
            "val a = 1\n\nval b = 1\n",
            Files.readString(Path.of(path)),
        )
    }

    @Test
    fun `a jbang script keeps its directives`() {
        val code = "///usr/bin/env jbang \"$0\"\n//DEPS a:b:1\n\nfun f(\n    a: Int,\n) = a\n"
        assertEquals(code, fixed("A.kt", code))
    }

    @Test
    fun `a removed else gives its lines the indentation of the if`() {
        val code = (
            "fun f(a: Boolean): Int {\n  if (a) {\n    return 1\n  } else {\n    if (b) {\n      c()\n    }\n    "
            + "return 2\n  }\n}\n"
        )
        val fixed = "fun f(a: Boolean): Int {\n  if (a) {\n    return 1\n  }\n  if (b) {\n    c()\n  }\n  return 2\n}\n"
        assertEquals(fixed, fixed("A.kt", code))
        val tabs = code.replace("  ", "\t")
        assertEquals(
            fixed.replace("  ", "    "),
            fixed("A.kt", tabs),
        )
    }

    @Test
    fun `a removed else keeps the lines of a raw string`() {
        val start = "fun f(a: Boolean): String {\n    if (a) {\n        return \"b\"\n    }"
        for (string in listOf(
            "\n            d\n        ",
            "x  \n${'$'}a  \n${'$'}{a}  \n  d  \n\n",
        )) {
            val fixed = "$start\n    val c = \"\"\"$string\"\"\"\n    return c\n}\n"
            assertEquals(
                fixed,
                fixed(
                    "A.kt",
                    "$start else {\n        val c = \"\"\"$string\"\"\"\n        return c\n    }\n}\n",
                ),
            )
            assertEquals(
                fixed,
                fixed(
                    "A.kt",
                    "$start else { val c = \"\"\"$string\"\"\"\n        return c\n    }\n}\n",
                ),
            )
        }
    }

    @Test
    fun `a rule turned off with Suppress does not report`() {
        val code = "@Suppress(\"no_else\")\nfun f(a: Boolean) {\n    if (a) print(1) else print(2)\n}\n"
        assertEquals(
            emptyList<Finding>(),
            findings("T.kt", code, WIDTH),
        )
    }

    @Test
    fun `code that does not parse fails the fix`() {
        assertInstanceOf(
            FixFailure.Parse::class.java,
            (fix("A.kt", "fun f( {\n", WIDTH) as Outcome.Err).failure,
        )
    }

    @Test
    fun `only the active rules run`() {
        val code = "fun b(): Int {\n    if (a) { return 1 } else { return 2 }\n}\n\nfun a() = 1\n"
        val none = ActiveRules(emptySet())
        assertEquals(
            0,
            run(
                sources(file(code)),
                active = none,
                write = false,
            ),
        )
        assertEquals(
            code,
            (fix("A.kt", code, WIDTH, none) as Outcome.Ok).value,
        )
        val order = ActiveRules(setOf(RuleName("sorted_functions")))
        assertEquals(
            listOf("sorted_functions"),
            findings("T.kt", code, WIDTH, order).map { it.rule }.distinct(),
        )
        val sorted = (fix("A.kt", code, WIDTH, order) as Outcome.Ok).value
        assertEquals(
            true,
            sorted.startsWith("fun a()") && "else" in sorted,
        )
    }

    @Test
    fun `the check fails on a problem`() {
        assertEquals(1, exitCode(problems = 1, write = false))
        assertEquals(0, exitCode(problems = 0, write = false))
    }

    @Test
    fun `the check reports a file that the fix would change`() {
        val path = file("fun f(a: Int, b: Int) {}\n")
        assertEquals(1, run(sources(path), write = false))
        assertEquals(
            "fun f(a: Int, b: Int) {}\n",
            Files.readString(Path.of(path)),
        )
    }

    @Test
    fun `the fix does not fail on a finding that it cannot fix`() {
        assertEquals(0, exitCode(problems = 1, write = true))
    }

    @Test
    fun `the fix gives a text that a second fix does not change`() {
        val code = (
            "class A {\n    fun b(a: Boolean): Int {\n        if (a) {\n            return 1\n        } else {\n"
            + "            return 2\n        }\n    }\n\n    val z = 1\n    fun a() = listOf(\n        1,\n        2\n"
            + "    )\n}\n"
        )
        val fixed = fixed("A.kt", code)
        val expected = (
            "class A {\n    val z = 1\n\n    fun a() = listOf(1, 2)\n\n    fun b(a: Boolean): Int {\n"
            + "        if (a) {\n            return 1\n        }\n        return 2\n    }\n}\n"
        )
        assertEquals(expected, fixed)
        assertEquals(fixed, fixed("A.kt", fixed))
    }

    @Test
    fun `the fix reports what it cannot fix`() {
        val path = file("infix fun Int.plus2(b: Int) {}\n")
        assertEquals(1, run(sources(path), write = true))
    }

    @Test
    fun `the fix writes the file`() {
        val path = file("fun f(a: Int, b: Int) {}\n")
        assertEquals(0, run(sources(path), write = true))
        assertEquals(
            "fun f(\n    a: Int,\n    b: Int,\n) {}\n",
            Files.readString(Path.of(path)),
        )
    }

    private fun file(code: String): String {
        val path = dir.resolve("A.kt")
        Files.writeString(path, code)
        return path.toString()
    }

    /** The text that the fix of [code] gives. */
    private fun fixed(
        name: String,
        code: String,
    ): String {
        return (fix(name, code, WIDTH) as Outcome.Ok).value
    }

    private fun sources(path: String): List<SourceFile> {
        return listOf(SourceFile(path, WIDTH))
    }
}
