package me.kevinlot.hardening.kotlin

import java.nio.file.Files
import java.nio.file.Path
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertInstanceOf
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.io.TempDir

private val WIDTH = LineWidth(120)

class FormatTest {
    @TempDir
    lateinit var dir: Path

    @Test
    fun `a call keeps its line without the rule of the arguments`() {
        val code = "val a = f(${"a".repeat(30)}, ${"b".repeat(30)})\n"
        assertEquals(
            Outcome.Ok(code),
            formatted(
                "a.kts",
                code,
                WIDTH,
                ActiveRules(emptySet()),
            ),
        )
        val cut = "val a = f(\n    ${"a".repeat(30)},\n    ${"b".repeat(30)},\n)\n"
        assertEquals(
            Outcome.Ok(cut),
            formatted(
                "a.kts",
                code,
                WIDTH,
                ActiveRules(setOf(ONE_ARGUMENT_PER_LINE)),
            ),
        )
    }

    @Test
    fun `a file with the line ends of Windows gets those of Unix`() {
        val path = file("val a = 1\r\n\r\nval b = 1\r\n")
        assertEquals(
            1,
            formatFiles(sources(path), write = false),
        )
        assertEquals(
            0,
            formatFiles(sources(path), write = true),
        )
        assertEquals(
            "val a = 1\n\nval b = 1\n",
            Files.readString(Path.of(path)),
        )
    }

    @Test
    fun `code that does not parse stays`() {
        val code = "fun f( {\n"
        assertInstanceOf(
            FixFailure.Parse::class.java,
            (formatted("A.kt", code, WIDTH) as Outcome.Err).failure,
        )
        val path = file(code)
        assertEquals(
            1,
            formatFiles(sources(path), write = true),
        )
        assertEquals(code, Files.readString(Path.of(path)))
    }

    @Test
    fun `the check reports a file that is not in the layout, and does not write`() {
        val code = "fun f(a: Int, b: Int) {}\n"
        val path = file(code)
        assertEquals(
            1,
            formatFiles(sources(path), write = false),
        )
        assertEquals(code, Files.readString(Path.of(path)))
    }

    @Test
    fun `the format does not apply the rules`() {
        val path = file("fun b() {}\n\nfun a() = 1\n")
        assertEquals(
            0,
            formatFiles(sources(path), write = false),
        )
    }

    @Test
    fun `the format writes the file`() {
        val path = file("fun f(a: Int, b: Int) {}\n")
        assertEquals(
            0,
            formatFiles(sources(path), write = true),
        )
        assertEquals(
            "fun f(\n    a: Int,\n    b: Int,\n) {}\n",
            Files.readString(Path.of(path)),
        )
        assertEquals(
            0,
            formatFiles(sources(path), write = false),
        )
    }

    private fun file(code: String): String {
        val path = dir.resolve("A.kt")
        Files.writeString(path, code)
        return path.toString()
    }

    private fun sources(path: String): List<SourceFile> {
        return listOf(SourceFile(path, WIDTH))
    }
}
