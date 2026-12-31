package me.kevinlot.hardening.kotlin

import java.io.File
import me.kevinlot.hardening.kotlin.rules.AliasOnlyForFunctionRule
import me.kevinlot.hardening.kotlin.rules.CatchOnlyExceptionRule
import me.kevinlot.hardening.kotlin.rules.DeclarationOrderRule
import me.kevinlot.hardening.kotlin.rules.FunctionBody
import me.kevinlot.hardening.kotlin.rules.LINE_WIDTH
import me.kevinlot.hardening.kotlin.rules.LineWidthRule
import me.kevinlot.hardening.kotlin.rules.NoElse
import me.kevinlot.hardening.kotlin.rules.NoForcedValueRule
import me.kevinlot.hardening.kotlin.rules.NoInfixDeclarationRule
import me.kevinlot.hardening.kotlin.rules.NoKotlinResultRule
import me.kevinlot.hardening.kotlin.rules.NoThrowRule
import me.kevinlot.hardening.kotlin.rules.NoTupleRule
import me.kevinlot.hardening.kotlin.rules.SHORT_COMMENTS
import me.kevinlot.hardening.kotlin.rules.ShortComments
import me.kevinlot.hardening.kotlin.rules.SortedArgumentsRule
import me.kevinlot.hardening.kotlin.rules.SortedCasesRule
import me.kevinlot.hardening.kotlin.rules.SortedFunctionsRule
import me.kevinlot.hardening.kotlin.rules.TypedIdentifierRule
import org.jetbrains.kotlin.com.intellij.psi.PsiErrorElement
import org.jetbrains.kotlin.com.intellij.psi.util.PsiTreeUtil

/** The most runs of the fix: a run can make the fix of another rule possible. */
private const val MAX_RUNS = 5

/** The source set of a file of Gradle: `main`, `test`, `androidTest`. */
private val SOURCE_SET = Regex("(?:^|/)src/([A-Za-z0-9]+)/(?:java|kotlin)/")

/** The folder of the tests of a project without source sets. */
private val TEST_FOLDER = Regex("(^|/)test/")

/**
 * The name of a source set of tests or of their helpers: `test`, `testDebug`, `testFixtures`, `androidTest`,
 * `androidTestDebug`.
 */
private val TEST_SET = Regex("test([A-Z].*)?|.*Test([A-Z].*)?")

/** The rules that change the code, in this order. */
private val FIX_RULES: List<() -> HardeningRule> = listOf(
    ::DeclarationOrderRule,
    ::SortedFunctionsRule,
    ::SortedArgumentsRule,
)

/** The rules that report: those of the fix, then those without a fix. */
private val CHECK_RULES: List<() -> HardeningRule> = (
    FIX_RULES
    + listOf(
        ::AliasOnlyForFunctionRule,
        ::CatchOnlyExceptionRule,
        ::NoForcedValueRule,
        ::NoInfixDeclarationRule,
        ::NoKotlinResultRule,
        ::NoThrowRule,
        ::NoTupleRule,
        ::SortedCasesRule,
        ::TypedIdentifierRule,
    )
)

/** The rules that read the width of a line. */
private val WIDTH_RULES = setOf(LAYOUT, LINE_WIDTH, SHORT_COMMENTS)

/** Why the fix of a file cannot give a text. */
sealed interface FixFailure : Failure {
    data class NeverStable(
        val runs: Int,
    ) : FixFailure {
        override val message = "the fix still changes the file after $runs runs: two rules undo each other"
    }

    data class Parse(
        val description: String,
        val position: String,
    ) : FixFailure {
        override val message = "the code does not parse at $position: $description"
    }
}

/**
 * The exit code of the tool. The fix fails on no finding: it gives what it cannot fix, and the caller commits what it
 * fixed. The check fails on each problem.
 */
fun exitCode(
    problems: Int,
    write: Boolean,
): Int {
    if (write || problems == 0) return 0
    return 1
}

/** The findings of the [active] rules on [code], the text of the file at [path]. */
fun findings(
    path: String,
    code: String,
    width: LineWidth,
    active: ActiveRules = ActiveRules(null),
): List<Finding> {
    val file = parse(File(path).name, code)
    val findings = mutableListOf<Finding>()
    (CHECK_RULES.map { it() } + LineWidthRule(width))
        .filter { active.has(it.ruleName) && (it.readsTests || !isTest(path)) }
        .forEach { it.run(file, findings = findings, fix = false) }
    for (rule in textRules(width).filter { active.has(it.ruleName) }) {
        rule.run(file, fix = false)
        findings += rule.findings
    }
    return findings
}

/**
 * The text of [code] with the fixes of the [active] rules, once it does not change more. Fails when two rules undo each
 * other.
 */
fun fix(
    name: String,
    code: String,
    width: LineWidth,
    active: ActiveRules = ActiveRules(null),
): Outcome<String, FixFailure> {
    val limit = if (active.has(ONE_ARGUMENT_PER_LINE)) ArgumentLimit.DEFAULT else ArgumentLimit.NONE
    var current = code
    repeat(
        MAX_RUNS,
    ) {
        val next = when (val ruled = rules(name, current, active, width)) {
            is Outcome.Err -> return ruled
            is Outcome.Ok -> if (active.has(LAYOUT)) layout(ruled.value, width, limit) else ruled.value
        }
        if (next == current) return Outcome.Ok(current)
        current = next
    }
    return Outcome.Err(FixFailure.NeverStable(MAX_RUNS))
}

/** Whether one of the [active] rules reads the width of a line. */
fun needsWidth(active: ActiveRules): Boolean {
    return WIDTH_RULES.any { active.has(it) }
}

/**
 * Fixes or checks each file of [files], and gives the number of problems. The fix writes the files and gives what it
 * cannot fix. The check gives each finding, and each file that the fix would change. Only the [active] rules run.
 */
fun run(
    files: List<SourceFile>,
    write: Boolean,
    active: ActiveRules = ActiveRules(null),
): Int {
    var problems = 0
    for ((path, width) in files) {
        val file = File(path)
        val source = file.readText()
        // The parser refuses the line ends of Windows.
        val code = source.replace("\r\n", "\n")
        if (isGenerated(content = code, path = path)) continue
        // Without the layout, the line ends of the file are not a finding.
        val expected = if (active.has(LAYOUT)) source else code
        val fixed = when (val outcome = fix(file.name, code, width, active)) {
            is Outcome.Err -> {
                problems++
                println("$path: the fix failed: ${outcome.failure.message}")
                continue
            }
            is Outcome.Ok -> outcome.value
        }
        if (fixed != expected && write) file.writeText(if (active.has(LAYOUT)) fixed else withLineEndsOf(source, fixed))
        if (fixed != expected && !write) {
            problems++
            println("$path: not in the layout of Hardening: run local:apply-rules-to-target in Hardening")
        }
        val text = if (write) fixed else code
        for (finding in findings(path, text, width, active).filter { !write || !it.fixable }) {
            problems++
            println("$path:${position(text, finding.offset)}: ${finding.message} [${finding.rule}]")
        }
    }
    return problems
}

/** Whether the file at [path] is a test or a helper of the tests. */
private fun isTest(path: String): Boolean {
    val unixPath = path.replace('\\', '/')
    val sourceSet = SOURCE_SET
        .find(unixPath)
        ?.groupValues
        ?.get(1)
        ?: return TEST_FOLDER.containsMatchIn(unixPath)
    return TEST_SET.matches(sourceSet)
}

/** The line and the column of [offset], from 1. */
private fun position(
    code: String,
    offset: Int,
): String {
    val before = code.substring(0, offset)
    return "${before.count { it == '\n' } + 1}:${offset - before.lastIndexOf('\n')}"
}

/** The rules that change the code: the order, then those that change the text. */
private fun rules(
    name: String,
    code: String,
    active: ActiveRules,
    width: LineWidth,
): Outcome<String, FixFailure> {
    val file = parse(name, code)
    // The parser gives a tree for broken code too: a fix of this tree could damage the file.
    val broken = PsiTreeUtil.findChildOfType(file, PsiErrorElement::class.java)
    if (broken != null) {
        return Outcome.Err(FixFailure.Parse(
            description = broken.errorDescription,
            position = position(code, broken.textRange.startOffset),
        ))
    }
    FIX_RULES
        .map { it() }
        .filter { active.has(it.ruleName) }
        .forEach { it.run(
            file,
            fix = true,
            findings = mutableListOf(),
        ) }
    val fixed = textRules(width)
        .filter { active.has(it.ruleName) }
        .fold(
            file.text,
        ) { text, rule -> rule.run(parse(name, text), fix = true) }
    return Outcome.Ok(fixed)
}

/** The rules that change the text after the others, in this order. */
private fun textRules(width: LineWidth): List<TextRule> {
    return listOf(
        FunctionBody(),
        NoElse(),
        ShortComments(width),
    )
}

/** The [code] with the line end that [source] has the most. */
private fun withLineEndsOf(
    source: String,
    code: String,
): String {
    val windows = source.split("\r\n").size - 1
    val unix = source.count { it == '\n' } - windows
    return if (windows > unix) code.replace("\n", "\r\n") else code
}
