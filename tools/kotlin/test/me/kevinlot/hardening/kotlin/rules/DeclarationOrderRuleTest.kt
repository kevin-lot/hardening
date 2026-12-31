package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.assertThatRule
import org.junit.jupiter.api.Test

class DeclarationOrderRuleTest {
    private companion object {
        const val CLASS_ORDER = "companion object, constructors, properties, functions, extensions, classes"
        const val FILE_ORDER = "type aliases, value classes, properties, classes with their extensions, other extensions, functions"

        fun message(
            name: String,
            order: String,
        ): String {
            return "The declaration '$name' is not in its place: $order"
        }
    }

    private val assertThatRule = assertThatRule { DeclarationOrderRule() }

    @Test
    fun `a class body in order`() {
        val code = (
            "abstract class C(val a: Int) {\n    companion object {}\n\n    constructor() : this(0)\n\n    lateinit "
            + "var b: String\n\n"
            + "    val x = 1\n\n    init {}\n\n    abstract val y: Int\n\n    val z get() = 2\n\n    private val w "
            + "get() = 3\n\n"
            + "    fun f() = x\n\n    fun Int.g() = 2\n\n    class A\n\n    object B\n}\n"
        )
        assertThatRule(code).hasNoLintViolations()
    }

    @Test
    fun `a const comes after the const that it reads`() {
        assertThatRule("object O {\n    const val B = 1\n\n    const val A = \"${'$'}B\"\n\n    const val C = 2\n}\n")
            .hasNoLintViolations()
    }

    @Test
    fun `a const moves before the const that reads it, the others by name`() {
        val code = "object O {\n    const val C = 2\n\n    const val A = \"${'$'}B\"\n\n    const val B = 1\n}\n"
        val formatted = "object O {\n    const val B = 1\n\n    const val A = \"${'$'}B\"\n\n    const val C = 2\n}\n"
        assertThatRule(code)
            .hasLintViolation(2, 15, message("C", CLASS_ORDER))
            .isFormattedAs(formatted)
    }

    @Test
    fun `a file in order`() {
        val code = (
            "typealias Id = Int\n\n@JvmInline\nvalue class V(val x: Int)\n\nval V.y get() = x\n\n"
            + "const val B = 1\n\nval a = 2\n\nsealed interface S\n\ninterface I\n\n"
            + "data class D(val y: Int, val x: Int)\n\nclass A\n\nval A.size get() = 0\n\n"
            + "fun A?.orEmpty() = A()\n\nfun A.render() = \"\"\n\n"
            + "object O\n\nprivate class P\n\nfun Int.g() = 2\n\nfun String.f() = 3\n\nfun f() = 1\n"
        )
        assertThatRule(code).hasNoLintViolations()
    }

    @Test
    fun `a function before a class moves after it with its comments`() {
        val code = "val x = 1\n\n// Why f.\nfun f() = 1\n\n/** C. */\nclass C\n"
        val formatted = "val x = 1\n\n/** C. */\nclass C\n\n// Why f.\nfun f() = 1\n"
        assertThatRule(code)
            .hasLintViolation(4, 5, message("f", FILE_ORDER))
            .isFormattedAs(formatted)
    }

    @Test
    fun `a moved function gets a blank line`() {
        val code = "class C {\n    fun f() = 1\n    val a = 1\n}\n"
        val formatted = "class C {\n    val a = 1\n\n    fun f() = 1\n}\n"
        assertThatRule(code)
            .hasLintViolation(2, 9, message("f", CLASS_ORDER))
            .isFormattedAs(formatted)
    }

    @Test
    fun `a private class goes after the public ones`() {
        val code = "private class A\n\nobject B\n"
        assertThatRule(code)
            .hasLintViolation(1, 15, message("A", FILE_ORDER))
            .isFormattedAs("object B\n\nprivate class A\n")
    }

    @Test
    fun `an extension moves after its class`() {
        val code = "fun Doc.render() = 1\n\nclass Doc\n\nclass Page\n"
        val formatted = "class Doc\n\nfun Doc.render() = 1\n\nclass Page\n"
        assertThatRule(code)
            .hasLintViolation(1, 9, message("render", FILE_ORDER))
            .isFormattedAs(formatted)
    }

    @Test
    fun `an extension moves after the functions, before the nested classes`() {
        val code = "class C {\n    fun Int.a() = 1\n\n    class A\n\n    fun b() = 2\n}\n"
        val formatted = "class C {\n    fun b() = 2\n\n    fun Int.a() = 1\n\n    class A\n}\n"
        assertThatRule(code)
            .hasLintViolation(2, 13, message("a", CLASS_ORDER))
            .isFormattedAs(formatted)
    }

    @Test
    fun `classes are sorted by kind, then by name`() {
        val code = "class B\n\nclass A\n\ninterface I\n"
        val formatted = "interface I\n\nclass A\n\nclass B\n"
        assertThatRule(code)
            .hasLintViolation(1, 7, message("B", FILE_ORDER))
            .isFormattedAs(formatted)
    }

    @Test
    fun `const and lateinit come before the properties with an initializer`() {
        val code = "class C {\n    val a = 1\n\n    lateinit var b: String\n}\n"
        val formatted = "class C {\n    lateinit var b: String\n\n    val a = 1\n}\n"
        assertThatRule(code)
            .hasLintViolation(2, 9, message("a", CLASS_ORDER))
            .isFormattedAs(formatted)
    }

    @Test
    fun `extensions of other types are sorted by type, then by name`() {
        val code = "fun String.a() = 1\n\nfun Int.b() = 2\n"
        val formatted = "fun Int.b() = 2\n\nfun String.a() = 1\n"
        assertThatRule(code)
            .hasLintViolation(1, 12, message("a", FILE_ORDER))
            .isFormattedAs(formatted)
    }

    @Test
    fun `moved properties keep their blank lines, and a long one gets one`() {
        val code = (
            "object O {\n    val a = 1\n    val b = 2\n\n    const val C = 3\n    const val D = 4\n    val e =\n    "
            + "    listOf(1)\n}\n"
        )
        val formatted = (
            "object O {\n    const val C = 3\n    const val D = 4\n\n    val a = 1\n    val b = 2\n\n    val e =\n  "
            + "      listOf(1)\n}\n"
        )
        assertThatRule(code)
            .hasLintViolation(2, 9, message("a", CLASS_ORDER))
            .isFormattedAs(formatted)
    }

    @Test
    fun `properties with an initializer keep their order`() {
        assertThatRule("class C {\n    private val b = 1\n\n    val a = b\n\n    init {}\n\n    val c = a\n}\n")
            .hasNoLintViolations()
    }

    @Test
    fun `secondary constructors come before the properties`() {
        val code = "class C(val a: Int) {\n    val x = 1\n\n    constructor() : this(0)\n}\n"
        val formatted = "class C(val a: Int) {\n    constructor() : this(0)\n\n    val x = 1\n}\n"
        assertThatRule(code)
            .hasLintViolation(2, 9, message("x", CLASS_ORDER))
            .isFormattedAs(formatted)
    }

    @Test
    fun `short properties of one group stay together, with a blank line between groups`() {
        val code = "class C {\n    lateinit var c: String\n    val x = 1\n    lateinit var a: String\n}\n"
        val formatted = "class C {\n    lateinit var a: String\n    lateinit var c: String\n\n    val x = 1\n}\n"
        assertThatRule(code)
            .hasLintViolation(2, 18, message("c", CLASS_ORDER))
            .isFormattedAs(formatted)
    }

    @Test
    fun `the companion object moves first, and the nested classes last`() {
        val code = (
            "class C {\n    val x = 1\n\n    class A\n\n    fun f() = x\n\n    /** Shared. */\n    companion object "
            + "{\n        const "
            + "val Y = 2\n    }\n}\n"
        )
        val formatted = (
            "class C {\n    /** Shared. */\n    companion object {\n        const val Y = 2\n    }\n\n    val x = "
            + "1\n\n    fun f() = x\n"
            + "\n    class A\n}\n"
        )
        assertThatRule(code)
            .hasLintViolation(2, 9, message("x", CLASS_ORDER))
            .isFormattedAs(formatted)
    }

    @Test
    fun `the entries of an enum stay first`() {
        assertThatRule("enum class E {\n    B,\n    A,\n    ;\n\n    companion object\n\n    fun f() = 1\n}\n")
            .hasNoLintViolations()
    }
}
