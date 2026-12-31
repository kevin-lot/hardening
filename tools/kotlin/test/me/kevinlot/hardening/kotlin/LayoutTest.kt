package me.kevinlot.hardening.kotlin

import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test

private val WIDTH = LineWidth(120)

class LayoutTest {
    @Test
    fun `a block with one statement goes on one line`() {
        assertLayout(
            "val a = b { c() }\n",
            "val a = b {\n    c()\n}\n",
        )
        assertLayout(
            "val a = b { c -> c }\n",
            "val a = b { c ->\n    c\n}\n",
        )
        assertStays("val a = b {\n    // Why.\n    c()\n}\n")
        assertStays("val a = b {\n    c()\n    d()\n}\n")
        assertStays("val a = b {\n    c(\"${"a".repeat(130)}\")\n}\n")
    }

    @Test
    fun `a call over the width has one argument on each line`() {
        val name = "a".repeat(70)
        assertLayout(
            "val a = f(\n    $name,\n    $name,\n)\n",
            "val a = f($name, $name)\n",
        )
        assertLayout(
            "class A : B(\n    $name,\n    $name,\n)\n",
            "class A : B($name, $name)\n",
        )
        assertStays("val a = f(\"$name$name\")\n")
        assertStays("val a = \"\${f($name, $name)}\"\n")
    }

    @Test
    fun `a call that fits after the cut of its parent stays`() {
        val name = "a".repeat(30)
        assertLayout(
            "val a = f(\n    g($name, b),\n    $name,\n    c,\n)\n",
            "val a = f(g($name, b), $name, c)\n",
        )
    }

    @Test
    fun `a callback counts as an argument`() {
        val name = "a".repeat(70)
        val body = "        val b = $name\n        g($name)\n    }\n}\n"
        assertLayout(
            "fun f() {\n    return h(\n        file,\n    ) {\n$body",
            "fun f() {\n    return h(file) {\n$body",
        )
        assertStays("fun f() {\n    h {\n$body")
        assertStays("fun f() {\n    h(file) {\n        a()\n        b()\n    }\n}\n")
    }

    @Test
    fun `a chain of 2 calls has one link on each line before an elvis operator that starts a line`() {
        assertLayout(
            "val a = b(c) { d }\n    .e()\n    ?: f\n",
            "val a = b(c) { d }.e()\n    ?: f\n",
        )
        assertStays("val a = b(c) { d }.e() ?: f\n")
        assertStays("val a = b.e()\n    ?: f\n")
        assertStays("val a = b(c).e()\n")
    }

    @Test
    fun `a chain of a statement has one link on each line`() {
        assertLayout(
            "val a = b\n    .c\n    .d { return }\n",
            "val a = b.c.d {\n    return\n}\n",
        )
        val expected = "fun f() {\n    B[a]\n        ?.let { c(it) }\n        ?.let { return it }\n}\n"
        assertLayout(
            expected,
            "fun f() {\n    B[a]?.let { c(it) }\n            ?.let {\n                return it\n            }\n}\n",
        )
        assertLayout(
            "val a = b\n    .c()\n    ?.d\n    ?: e\n",
            "val a = b.c()?.d ?: e\n",
        )
        val block = "val a = b\n    .c {\n        d()\n        e()\n    }\n    .f()\n"
        assertLayout(
            block,
            "val a = b.c {\n    d()\n    e()\n}.f()\n",
        )
    }

    @Test
    fun `a chain of elvis operators over the width has one on each line`() {
        val name = "a".repeat(70)
        assertLayout(
            "val a = b\n    ?: $name\n    ?: $name\n",
            "val a = b ?: $name ?: $name\n",
        )
        assertStays("val a = b ?: c\n")
    }

    @Test
    fun `a chain outside a statement stays`() {
        assertStays("fun f() = a.b().c()\n")
        assertStays("val a = f(b.c().d())\n")
        assertStays("fun f() {\n    if (a.b().c()) return a.b().c()\n}\n")
        assertStays("val a = b.map { it.c().d() }\n")
    }

    @Test
    fun `a chain over the width has one call on each line`() {
        val name = "a".repeat(70)
        val links = "    .c($name)\n    .d { $name }\n"
        assertLayout(
            "val a = b\n$links",
            "val a =\n    b.c($name).d { $name }\n",
        )
        assertLayout(
            "val a = b\n$links",
            "val a = b.c($name)\n    .d { $name }\n",
        )
        assertLayout(
            "val a = b\n    .e\n$links",
            "val a = b.e.c($name).d { $name }\n",
        )
        assertLayout(
            "val a = b()\n$links",
            "val a = b().c($name).d { $name }\n",
        )
        assertLayout(
            "val a = b\n    ?.c($name)!!\n    .e\n    .d($name)\n",
            "val a = b?.c($name)!!.e.d($name)\n",
        )
    }

    @Test
    fun `a chain starts after a constructor`() {
        assertStays("val a = b.c.D()\n")
        assertStays("val a = B.C().d(e)\n")
        assertLayout(
            "val a = b.c.D()\n    .e()\n    .f()\n",
            "val a = b.c.D().e().f()\n",
        )
        assertLayout(
            "val a = b\n    .c()\n    .D()\n",
            "val a = b.c().D()\n",
        )
    }

    @Test
    fun `a chain starts after the name of a class or of a package`() {
        assertStays("val a = B.C.d()\n")
        assertLayout(
            "val a = b.c.D\n    .e()\n    .f()\n",
            "val a = b.c.D.e().f()\n",
        )
        assertStays("val a = b.c.d\n")
    }

    @Test
    fun `a chain that fits or that has a block on more lines stays`() {
        val name = "a".repeat(70)
        assertStays("val a = b.c()\n")
        assertStays("val a = b().c {\n    e($name)\n    e($name)\n}\n")
        assertStays("val a = f(b.c($name).d { $name })\n")
    }

    @Test
    fun `a class has its parameters and the arguments of its parent on their own lines`() {
        assertLayout(
            "class A(\n    b: Int,\n) : B(\n    b,\n)\n",
            "class A(b: Int) : B(b)\n",
        )
        assertLayout(
            "@JvmInline\nvalue class A(\n    val b: Int,\n)\n",
            "@JvmInline\nvalue class A(val b: Int)\n",
        )
        assertLayout(
            "object A : B(\n    1,\n)\n",
            "object A : B(1)\n",
        )
        assertLayout(
            "class A {\n    constructor(\n        b: Int,\n    ) : this(b, 0)\n}\n",
            "class A {\n    constructor(b: Int) : this(b, 0)\n}\n",
        )
    }

    @Test
    fun `a class without parameters stays`() {
        assertStays("class A() : B()\n")
        assertStays("class A : B, C {\n    val d = 1\n}\n")
    }

    @Test
    fun `a comment in a parameter list stays`() {
        val expected = "fun f(\n    a: Int, // the first\n    // the second\n    b: Int, // the end\n) = a\n"
        assertLayout(
            expected,
            "fun f(a: Int, // the first\n    // the second\n    b: Int // the end\n) = a\n",
        )
    }

    @Test
    fun `a comment in the arguments keeps them on their lines`() {
        assertStays("val a = f(\n    b, // Why b.\n    c,\n)\n")
    }

    @Test
    fun `a constructor with two parameters has one on each line`() {
        assertLayout(
            "class A(\n    val b: Int,\n    c: Int,\n) : B()\n",
            "class A(val b: Int, c: Int) : B()\n",
        )
        val secondary = "class A {\n    constructor(\n        b: Int,\n        c: Int,\n    ) : this()\n}\n"
        assertLayout(
            secondary,
            "class A {\n    constructor(b: Int, c: Int) : this()\n}\n",
        )
    }

    @Test
    fun `a cut condition has its operators at the start of the lines, without parentheses`() {
        for (operator in listOf("&&", "||")) {
            assertLayout(
                "val a = b\n    $operator c\n    $operator d\n",
                "val a = b $operator\n    c $operator d\n",
            )
            assertLayout(
                "fun f() {\n    return b\n        $operator c\n}\n",
                "fun f() {\n    return b $operator\n        c\n}\n",
            )
        }
        val block = "val a = b {\n    c()\n    d()\n}\n    && e {\n        c()\n        d()\n    }\n"
        assertLayout(
            block,
            "val a = b {\n    c()\n    d()\n} &&\ne {\n    c()\n    d()\n}\n",
        )
    }

    @Test
    fun `a cut expression uses the parentheses that are there`() {
        assertLayout(
            "val a = f(\n    \"b\"\n    + \"c\",\n    d,\n)\n",
            "val a = f(\n    \"b\" +\n        \"c\",\n    d,\n)\n",
        )
        assertLayout(
            "val a = f(\n    d,\n    b\n    + c,\n)\n",
            "val a = f(d, b +\n    c)\n",
        )
        assertLayout(
            "val a = f(\n    b = (\n        c\n        + d\n    ),\n)\n",
            "val a = f(\n    b = c +\n        d,\n)\n",
        )
        assertLayout(
            "fun f() {\n    if (\n        b\n        && c\n    ) d()\n}\n",
            "fun f() {\n    if (b &&\n        c\n    ) d()\n}\n",
        )
        assertLayout(
            "val a = b\n    && (\n        c\n        || d\n    )\n",
            "val a = b &&\n    (c ||\n        d)\n",
        )
    }

    @Test
    fun `a cut sum has its operators at the start of the lines, in parentheses`() {
        assertLayout(
            "val a = (\n    b\n    + c\n    + d\n)\n",
            "val a = b +\n    c + d\n",
        )
        assertLayout(
            "val a = (\n    b\n    + c\n)\n",
            "val a =\n    b +\n        c\n",
        )
        assertLayout(
            "fun f(): B {\n    return (\n        b\n        + c\n    )\n}\n",
            "fun f(): B {\n    return b +\n        c\n}\n",
        )
        val block = "val a = (\n    b {\n        c()\n        d()\n    }\n    + e\n)\n"
        assertLayout(
            block,
            "val a = b {\n    c()\n    d()\n} +\n    e\n",
        )
    }

    @Test
    fun `a declaration annotation goes on its own line`() {
        val expected = "class A {\n    @Test\n    fun a() = 1\n\n    @Volatile\n    @JvmField\n    private var b = 2\n}\n"
        assertLayout(
            expected,
            "class A {\n    @Test fun a() = 1\n\n    @Volatile @JvmField private var b = 2\n}\n",
        )
    }

    @Test
    fun `a function body starts on the line of its equals sign`() {
        assertLayout(
            "fun f(): Int = g()\n",
            "fun f(): Int =\n    g()\n",
        )
        assertLayout(
            "fun f(\n    a: Int,\n    b: Int,\n) = a\n",
            "fun f(\n    a: Int,\n    b: Int,\n) =\n    a\n",
        )
        assertLayout(
            "val a: Int\n    get() = g()\n",
            "val a: Int\n    get() =\n        g()\n",
        )
        assertLayout(
            "fun f() = g\n    .h()\n    .i { it }\n",
            "fun f() =\n    g\n        .h()\n        .i { it }\n",
        )
        assertStays("fun f() = // Why.\n    g()\n")
        assertStays("fun f() =\n    ${"a".repeat(131)}\n")
    }

    @Test
    fun `a function with one parameter stays`() {
        assertStays("fun f(a: Int) = a\n")
        assertStays("fun f() = 1\n")
    }

    @Test
    fun `a function with two parameters has one on each line`() {
        val expected = "class A {\n    override fun f(\n        a: Int,\n        b: Int,\n    ) = a\n}\n"
        assertLayout(
            expected,
            "class A {\n    override fun f(a: Int, b: Int) = a\n}\n",
        )
        assertLayout(
            expected,
            "class A {\n    override fun f(a: Int,\n                   b: Int) = a\n}\n",
        )
        assertLayout(
            expected,
            "class A {\n    override fun f( a: Int, b: Int, ) = a\n}\n",
        )
    }

    @Test
    fun `a lambda and a function type stay on one line`() {
        assertStays("val f: (Int, Int) -> Int = { a, b -> a + b }\n")
    }

    @Test
    fun `a list on more lines ends with a comma`() {
        assertLayout(
            "val a: B<\n    C,\n    D,\n> = b\n",
            "val a: B<\n    C,\n    D\n> = b\n",
        )
        assertLayout(
            "val a = f(\n    1, // one\n)\n",
            "val a = f(\n    1 // one\n)\n",
        )
        assertLayout(
            "val a = b[\n    1,\n]\n",
            "val a = b[\n    1\n]\n",
        )
        assertLayout(
            "val a: Map<\n    Int,\n    Int,\n> = b\n",
            "val a: Map<\n    Int,\n    Int\n> = b\n",
        )
        assertLayout(
            "enum class A {\n    B,\n    C,\n}\n",
            "enum class A {\n    B,\n    C\n}\n",
        )
    }

    @Test
    fun `a list on one line stays`() {
        assertStays("val a = f(1, 2)\n")
        assertStays("enum class A { B, C }\n")
        assertStays("val a = f(\n)\n")
    }

    @Test
    fun `a parameter annotation stays in its line`() {
        assertStays("fun f(@Suppress(\"x\") a: Int) = a\n")
        assertLayout(
            "fun f(\n    @Suppress(\"x\") a: Int,\n    b: Int,\n) = a\n",
            "fun f(@Suppress(\"x\") a: Int, b: Int) = a\n",
        )
    }

    @Test
    fun `a parenthesis of an expression has no comma`() {
        assertStays("val a = (\n    1 + 2\n)\n")
        assertStays("fun f() {\n    if (\n        a\n    ) b()\n}\n")
    }

    @Test
    fun `a property accessor stays on its line`() {
        assertStays("class K {\n    var value: Int? = null\n        private set\n\n    val size: Int\n        get() = 1\n}\n")
    }

    @Test
    fun `a short call goes on one line`() {
        assertLayout(
            "val a = f(1, 2)\n",
            "val a = f(\n    1,\n    2,\n)\n",
        )
        assertLayout(
            "val a = f(g(1), 2)\n",
            "val a = f(\n    g(\n        1,\n    ),\n    2,\n)\n",
        )
        assertLayout(
            "val a = f(1) {\n    b()\n    c()\n}\n",
            "val a = f(\n    1,\n) {\n    b()\n    c()\n}\n",
        )
        assertStays("val a = f(\n    1,\n    2,\n).${"a".repeat(130)}\n")
    }

    @Test
    fun `a string that has no place to be cut, or on more lines, stays`() {
        val name = "a".repeat(150)
        assertStays("val a = \"$name\"\n")
        assertStays("val a = \"$name \"\n")
        assertStays("val a = \"\"\"$name $name\"\"\"\n")
        assertStays("val a = \"${"$"}{b(\"${"a".repeat(70)} ${"a".repeat(70)}\")}\"\n")
    }

    @Test
    fun `a string that is too long is cut after a space or a line break`() {
        val name = "a".repeat(70)
        assertLayout(
            "val a = (\n    \"$name \"\n    + \"$name\"\n)\n",
            "val a = \"$name $name\"\n",
        )
        assertLayout(
            "val a = (\n    \"$name\\n\"\n    + \"$name\"\n)\n",
            "val a = \"$name\\n$name\"\n",
        )
        assertLayout(
            "val a = f(\n    \"$name \"\n    + \"$name\",\n)\n",
            "val a = f(\"$name $name\")\n",
        )
        assertLayout(
            "val a = b\n    .c()\n    .d(\n        \"$name \"\n        + \"$name\",\n    )\n",
            "val a = b.c().d(\"$name $name\")\n",
        )
        assertLayout(
            "val a = (\n    \"$name \"\n    + \"$name\"\n).b()\n",
            "val a = \"$name $name\".b()\n",
        )
        assertLayout(
            "val a = (\n    b\n    + (\n        \"$name \"\n        + \"$name\"\n    )\n)\n",
            "val a = b + \"$name $name\"\n",
        )
    }

    @Test
    fun `a tab between the code becomes 4 spaces`() {
        val expected = "class A {\n    fun b(\n        c: Int,\n        d: Int,\n    ) = \"\t\"\n}\n"
        assertLayout(
            expected,
            "class A {\n\tfun b(c: Int, d: Int) = \"\t\"\n}\n",
        )
    }

    @Test
    fun `a type annotation stays in its line`() {
        assertStays("val f: @Composable () -> Unit = {}\n")
    }

    @Test
    fun `a value starts on the line of its equals sign`() {
        val name = "a".repeat(66)
        val list = "listOf(\n    // Why.\n    1,\n)\n"
        assertLayout(
            "val a = $list",
            "val a =\n    listOf(\n        // Why.\n        1,\n    )\n",
        )
        assertLayout(
            "val a = f(\n    $name,\n    $name,\n)\n",
            "val a =\n    f($name, $name)\n",
        )
        assertLayout(
            "fun f() {\n    a = b\n    a += b\n}\n",
            "fun f() {\n    a =\n        b\n    a +=\n        b\n}\n",
        )
        assertLayout(
            "fun f(a: Int = 1) = a\n",
            "fun f(a: Int =\n    1) = a\n",
        )
        assertStays("val a = // Why.\n    b\n")
        assertStays("val a =\n    \"${"a".repeat(132)}\"\n")
    }

    @Test
    fun `an expression over the width is cut at its operators`() {
        val name = "a".repeat(70)
        assertLayout(
            "val a = (\n    $name\n    + $name\n)\n",
            "val a =\n    $name + $name\n",
        )
        assertLayout(
            "fun f() {\n    if (\n        $name\n        && $name\n    ) b()\n}\n",
            "fun f() {\n    if ($name && $name) b()\n}\n",
        )
    }

    @Test
    fun `an expression that fits, or with a comment next to an operator, stays`() {
        assertStays("val a = b + c && d || e\n")
        assertStays("val a = b + // Why.\n    c\n")
        assertStays("val a = b - c\n")
        assertStays("val a = b + c {\n    d()\n    e()\n}\n")
    }

    @Test
    fun `the arguments of an anonymous object and of an enum entry stay`() {
        assertStays("val a = object : B(1) {}\n")
        assertStays("enum class A(\n    val b: Int,\n) {\n    C(1),\n    D(2),\n}\n")
    }

    @Test
    fun `the end of the entries of an enum is on its own line`() {
        val expected = "enum class A {\n    B,\n    C,\n    ;\n\n    fun d() = 1\n}\n"
        assertLayout(
            expected,
            "enum class A {\n    B,\n    C;\n\n    fun d() = 1\n}\n",
        )
        assertLayout(
            expected,
            "enum class A {\n    B,\n    C\n    ;\n\n    fun d() = 1\n}\n",
        )
        assertStays("enum class A { B, C; fun d() = 1 }\n")
    }

    @Test
    fun `the interfaces follow the parent`() {
        val expected = "class A(\n    b: Int,\n) : B(\n    b,\n), C, D {\n    val e = 1\n}\n"
        assertLayout(
            expected,
            "class A(b: Int) : B(b), C, D {\n    val e = 1\n}\n",
        )
        assertLayout(
            expected,
            "class A(b: Int) :\n    B(\n        b,\n    ),\n    C,\n    D {\n    val e = 1\n}\n",
        )
        val name = "I".repeat(100)
        assertStays("class A :\n    $name,\n    $name\n")
    }

    @Test
    fun `the layout of the author stays where no rule applies`() {
        assertStays(
            "fun f() {\n    // The first part\n    // and the second part.\n    a\n        .b()\n        .c { it + "
            + "1 }\n}\n",
        )
    }

    @Test
    fun `the length counts the spaces and the commas of a string`() {
        val text = "\"" + "  ,)".repeat(26) + "\""
        assertStays("val a = f(\n    $text,\n    bcd,\n)\n")
    }

    @Test
    fun `the lines of an argument move with it`() {
        val name = "a".repeat(70)
        val expected = "val a = f(\n    b,\n    {\n        $name\n        $name\n    },\n    c,\n)\n"
        assertLayout(
            expected,
            "val a = f(b, {\n    $name\n    $name\n}, c)\n",
        )
    }

    /** The layout of [code] is [expected], and a second run changes nothing. */
    private fun assertLayout(
        expected: String,
        code: String,
    ) {
        assertEquals(expected, layout(code, WIDTH))
        assertEquals(expected, layout(expected, WIDTH))
    }

    private fun assertStays(code: String) {
        assertLayout(code = code, expected = code)
    }
}
