package me.kevinlot.hardening.kotlin.rules

import java.nio.file.Path
import kotlin.io.path.readText
import me.kevinlot.hardening.kotlin.Finding
import me.kevinlot.hardening.kotlin.parse
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertNotEquals
import org.junit.jupiter.api.Test

/** The order that order-kotlin.md gives is the order of the tool. */
class OrderKotlinRuleTest {
    private val rule = Path
        .of("../../prompts-export/apply-guidelines-generated/rules/order-kotlin.md")
        .readText()

    @Test
    fun `the example is in the order of the tool`() {
        val example = rule
            .substringAfter("\n## Example\n\n```kotlin\n")
            .substringBefore("```")
        assertEquals(emptyList<String>(), findings(example))
    }

    @Test
    fun `the section Class body gives the order of the tool`() {
        check(
            "Class body",
            mapOf(
                "`companion object`" to listOf("companion object N"),
                "Secondary constructors" to listOf("constructor(N: Int) : this()"),
                "Properties, also the extensions" to listOf("val N = 1", "val Int.N get() = 1"),
                "Functions" to listOf("fun N() = 1"),
                "Extension functions" to listOf("fun Int.N() = 1"),
                "Nested classes and objects" to listOf("class N", "object N"),
            ),
        )
    }

    @Test
    fun `the section Classes gives the order of the tool`() {
        val kinds = mapOf(
            "`sealed interface`" to listOf("sealed interface N"),
            "`sealed class`" to listOf("sealed class N"),
            "`interface` and `fun interface`" to listOf(
                "interface N",
                "fun interface N { fun f() }",
            ),
            "`abstract class`" to listOf("abstract class N"),
            "`open class`" to listOf("open class N"),
            "`enum class`" to listOf("enum class N"),
            "`annotation class`" to listOf("annotation class N"),
            "`data class`" to listOf("data class N(val x: Int)"),
            "`class` and `inner class`" to listOf("class N", "inner class N"),
            "`object` and `data object`" to listOf("object N", "data object N"),
        )
        check("Classes", kinds)
    }

    @Test
    fun `the section File gives the order of the tool`() {
        val places = mapOf(
            "`typealias`" to listOf("typealias N = Int"),
            "`value class`, each one followed by its extensions" to listOf("value class N(val x: Int)"),
            "Properties" to listOf("val N = 1", "const val N = 1"),
            "Functions" to listOf("fun N() = 1"),
            "Classes, each one followed by its extensions" to listOf("class N", "interface N"),
            "Extensions of the types that the file does not declare" to listOf("fun Int.N() = 1", "val Int.N get() = 1"),
        )
        check("File", places, inFile = true)
    }

    @Test
    fun `the section Functions gives the order of the tool`() {
        check(
            "Functions",
            mapOf(
                "`abstract`, and a function of an interface without a body" to listOf("abstract fun N()"),
                "Public, with `open` and `override`" to listOf(
                    "fun N() = 1",
                    "open fun N() = 1",
                    "override fun N() = 1",
                ),
                "`internal`" to listOf("internal fun N() = 1"),
                "`protected`" to listOf("protected fun N() = 1"),
                "`private`" to listOf("private fun N() = 1"),
            ),
        )
    }

    @Test
    fun `the section Properties gives the order of the tool`() {
        check(
            "Properties",
            mapOf(
                "`const`" to listOf("const val N = 1"),
                "`lateinit`" to listOf("lateinit var N: String"),
                "Properties with an initializer, and the `init` blocks" to listOf("val N = 1", "init {}"),
                "Properties without an initializer: `abstract`, or with a getter only" to listOf(
                    "abstract val N: Int",
                    "val N get() = 1",
                ),
            ),
        )
    }

    /** Checks each place of [section] with the next one: [codes] gives the code of a place, where `N` is the name. */
    private fun check(
        section: String,
        codes: Map<String, List<String>>,
        inFile: Boolean = false,
    ) {
        val places = places(section)
        assertEquals(codes.keys, places.toSet())
        // The names go down: only the place can give the order.
        val variants = places.mapIndexed { index, place ->
            codes
                .getValue(place)
                .map { it.replace(
                    Regex("\\bN\\b"),
                    ('z' - index).toString(),
                ) }
        }
        for ((before, after) in variants.zipWithNext()) {
            for (first in before) {
                for (second in after) {
                    assertEquals(
                        emptyList<String>(),
                        findings(wrap("$first\n\n$second", inFile)),
                        "$first, then $second",
                    )
                    assertNotEquals(
                        emptyList<String>(),
                        findings(wrap("$second\n\n$first", inFile)),
                        "$second, then $first",
                    )
                }
            }
        }
    }

    private fun findings(code: String): List<String> {
        val findings = mutableListOf<Finding>()
        for (rule in listOf(
            DeclarationOrderRule(),
            SortedFunctionsRule(),
        )) {
            rule.run(
                parse("Test.kt", code),
                findings = findings,
                fix = false,
            )
        }
        return findings.map { it.message }
    }

    /** The places of [section], from its table or from its list. The text of a place stops at its first full stop. */
    private fun places(section: String): List<String> {
        val text = rule
            .substringAfter("\n## $section\n")
            .substringBefore("\n## ")
        return Regex(
            "^(?:\\| \\d+ \\| ([^|]*) \\||\\d+\\. (.*)$)",
            RegexOption.MULTILINE,
        )
            .findAll(text)
            .map { it.groupValues[1] + it.groupValues[2] }
            .map { it.split(Regex("\\.( |$)")).first() }
            .toList()
    }

    private fun wrap(
        code: String,
        inFile: Boolean,
    ): String {
        return if (inFile) "$code\n" else "abstract class C {\n$code\n}\n"
    }
}
