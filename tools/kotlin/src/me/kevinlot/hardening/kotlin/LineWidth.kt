package me.kevinlot.hardening.kotlin

import java.nio.charset.StandardCharsets
import java.nio.file.Path
import org.ec4j.core.Cache.Caches
import org.ec4j.core.Resource.Resources
import org.ec4j.core.ResourcePropertiesService

/** The most characters of a line. */
@JvmInline
value class LineWidth(
    val value: Int,
) {
    companion object {
        /** No limit, for a run where no active rule reads the width. */
        val NONE = LineWidth(Int.MAX_VALUE)
    }
}

/** The key of `.editorconfig` that gives the width of a line. */
private const val WIDTH_KEY = "max_line_length"

/** Why the tool does not know the width of a file. */
sealed interface WidthFailure : Failure {
    data class Missing(
        val path: String,
    ) : WidthFailure {
        override val message = "$path: no width of a line: set $WIDTH_KEY in the .editorconfig of the project, in [*.{kt,kts}]"
    }

    data class Other(
        val found: LineWidth,
        val path: String,
        val wanted: LineWidth,
    ) : WidthFailure {
        override val message = "$path: $WIDTH_KEY is ${found.value} in .editorconfig: set $WIDTH_KEY = ${wanted.value}"
    }
}

/** A file to check or to fix, with the width of its lines. */
data class SourceFile(
    val path: String,
    val width: LineWidth,
)

/**
 * The files at [paths] with the width that `.editorconfig` gives. Fails when a file has none, or another one than
 * [wanted].
 */
fun sourceFiles(
    paths: List<String>,
    wanted: LineWidth? = null,
): Outcome<List<SourceFile>, WidthFailure> {
    val service = ResourcePropertiesService
        .builder()
        .cache(Caches.permanent())
        .build()
    val files = mutableListOf<SourceFile>()
    for (path in paths) {
        val resource = Resources.ofPath(
            Path.of(path).toAbsolutePath().normalize(),
            StandardCharsets.UTF_8,
        )
        val width = service
            .queryProperties(resource)
            .properties[WIDTH_KEY]
            ?.sourceValue
            ?.toIntOrNull()
            ?.let { LineWidth(it) }
            ?: return Outcome.Err(WidthFailure.Missing(path))
        if (wanted != null && width != wanted) return Outcome.Err(WidthFailure.Other(
            found = width,
            path = path,
            wanted = wanted,
        ))
        files += SourceFile(path, width)
    }
    return Outcome.Ok(files)
}
