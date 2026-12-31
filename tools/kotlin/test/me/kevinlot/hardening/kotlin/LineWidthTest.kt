package me.kevinlot.hardening.kotlin

import java.nio.file.Files
import java.nio.file.Path
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertInstanceOf
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.io.TempDir

class LineWidthTest {
    @TempDir
    lateinit var dir: Path

    private val path: String
        get() {
            return dir
                .resolve("a/A.kt")
                .toString()
        }

    @Test
    fun `a file has the width of the editorconfig of its project`() {
        write("root = true\n\n[*.{kt,kts}]\nmax_line_length = 100\n")
        assertEquals(
            Outcome.Ok(listOf(SourceFile(path, LineWidth(100)))),
            sourceFiles(listOf(path)),
        )
    }

    @Test
    fun `a file without a width fails`() {
        for (config in listOf(
            "root = true\n",
            "root = true\n\n[*.kts]\nmax_line_length = 120\n",
            "root = true\n\n[*]\nmax_line_length = off\n",
        )) {
            write(config)
            assertInstanceOf(
                WidthFailure.Missing::class.java,
                (sourceFiles(listOf(path)) as Outcome.Err).failure,
            )
        }
    }

    @Test
    fun `another width than the wanted one fails`() {
        write("root = true\n\n[*]\nmax_line_length = 140\n")
        val failure = WidthFailure.Other(
            found = LineWidth(140),
            path = path,
            wanted = LineWidth(120),
        )
        assertEquals(
            Outcome.Err(failure),
            sourceFiles(listOf(path), LineWidth(120)),
        )
        assertInstanceOf(
            Outcome.Ok::class.java,
            sourceFiles(listOf(path), LineWidth(140)),
        )
    }

    private fun write(config: String) {
        Files.writeString(dir.resolve(".editorconfig"), config)
    }
}
