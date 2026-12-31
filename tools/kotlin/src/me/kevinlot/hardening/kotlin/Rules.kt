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
private val WIDTH_RULES = setOf(LINE_WIDTH, SHORT_COMMENTS)

/** Corrects the files with the [active] rules, and gives the number of files that it cannot correct. */
fun applyRules(
    files: List<SourceFile>,
    active: ActiveRules = ActiveRules(null),
): Int {
    return problems(
        files,
    ) { file, text ->
        val code = unixLines(text)
        when (val outcome = fix(
            File(file.path).name,
            code,
            file.width,
            active,
        )) {
            is Outcome.Err -> {
                println("${file.path}: the fix failed: ${outcome.failure.message}")
                1
            }
            is Outcome.Ok -> {
                if (outcome.value != code) {
                    File(file.path).writeText(withLineEndsOf(text, outcome.value))
                    println("${file.path}: corrected")
                }
                0
            }
        }
    }
}

/** Reports the findings of the [active] rules in the files, and gives their number. */
fun checkRules(
    files: List<SourceFile>,
    active: ActiveRules = ActiveRules(null),
): Int {
    return problems(
        files,
    ) { file, text ->
        val code = unixLines(text)
        when (val parsed = parseWhole(File(file.path).name, code)) {
            is Outcome.Err -> {
                println("${file.path}: no check: ${parsed.failure.message}")
                1
            }
            is Outcome.Ok -> report(
                file.path,
                code,
                findings(file.path, code, file.width, active),
            )
        }
    }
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
    var current = code
    repeat(
        MAX_RUNS,
    ) {
        val next = when (val ruled = rules(name, current, active, width)) {
            is Outcome.Err -> return ruled
            is Outcome.Ok -> ruled.value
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

/** Prints the [findings] in [code], and gives their number. */
private fun report(
    path: String,
    code: String,
    findings: List<Finding>,
): Int {
    for (finding in findings) {
        println("$path:${position(code, finding.offset)}: ${finding.message} [${finding.rule}]")
    }
    return findings.size
}

/** The rules that change the code: the order, then those that change the text. */
private fun rules(
    name: String,
    code: String,
    active: ActiveRules,
    width: LineWidth,
): Outcome<String, FixFailure> {
    val file = when (val parsed = parseWhole(name, code)) {
        is Outcome.Err -> return parsed
        is Outcome.Ok -> parsed.value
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
