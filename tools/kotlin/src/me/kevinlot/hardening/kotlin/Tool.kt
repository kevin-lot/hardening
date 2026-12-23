package me.kevinlot.hardening.kotlin

import java.io.File
import me.kevinlot.hardening.kotlin.rules.AliasOnlyForFunctionRule
import me.kevinlot.hardening.kotlin.rules.DeclarationOrderRule
import me.kevinlot.hardening.kotlin.rules.NoElse
import me.kevinlot.hardening.kotlin.rules.NoInfixDeclarationRule
import me.kevinlot.hardening.kotlin.rules.NoTupleRule
import me.kevinlot.hardening.kotlin.rules.ShortCommentsRule
import me.kevinlot.hardening.kotlin.rules.SortedArgumentsRule
import me.kevinlot.hardening.kotlin.rules.SortedFunctionsRule
import org.jetbrains.kotlin.com.intellij.psi.PsiErrorElement
import org.jetbrains.kotlin.com.intellij.psi.util.PsiTreeUtil

/** The most runs of the fix: a run can make the fix of another rule possible. */
private const val MAX_RUNS = 5

/** The rules that change the code, in this order. */
private val FIX_RULES: List<() -> HardeningRule> = listOf(::DeclarationOrderRule, ::SortedFunctionsRule, ::SortedArgumentsRule)

/** The rules that report: those of the fix, then those without a fix. */
private val CHECK_RULES: List<() -> HardeningRule> = (
    FIX_RULES
    + listOf(::AliasOnlyForFunctionRule, ::NoInfixDeclarationRule, ::NoTupleRule, ::ShortCommentsRule)
)

/**
 * The exit code of the tool. The fix fails on no finding: it gives what it cannot fix, and the caller commits what it fixed. The check
 * fails on each problem.
 */
fun exitCode(
    problems: Int,
    write: Boolean,
): Int {
    if (write || problems == 0) return 0
    return 1
}

/** The findings of all the rules on [code]. */
fun findings(
    name: String,
    code: String,
): List<Finding> {
    val file = parse(name, code)
    val findings = mutableListOf<Finding>()
    for (rule in CHECK_RULES) rule().run(file, findings = findings, fix = false)
    val noElse = NoElse()
    noElse.run(file, fix = false)
    return findings + noElse.findings
}

/** The fixed text of [code], once it does not change more. Fails when two rules undo each other. */
fun fix(
    name: String,
    code: String,
): String {
    var current = code
    repeat(MAX_RUNS) {
        val next = layout(rules(name, current))
        if (next == current) return current
        current = next
    }
    error("the fix still changes the file after $MAX_RUNS runs: two rules undo each other")
}

/**
 * Fixes or checks each file of [paths], and gives the number of problems. The fix writes the files and gives what it cannot fix. The check
 * gives each finding, and each file that the fix would change.
 */
fun run(
    paths: List<String>,
    write: Boolean,
): Int {
    var problems = 0
    for (path in paths) {
        val file = File(path)
        val source = file.readText()
        // The parser refuses the line ends of Windows.
        val code = source.replace("\r\n", "\n")
        if (isGenerated(content = code, path = path)) continue
        val fixed = runCatching { fix(file.name, code) }
            .getOrElse {
                problems++
                println("$path: the fix failed: ${it.message}")
                continue
            }
        if (fixed != source && write) file.writeText(fixed)
        if (fixed != source && !write) {
            problems++
            println("$path: not in the layout of Hardening: run local:fix-repos in Hardening")
        }
        val text = if (write) fixed else code
        for (finding in findings(file.name, text).filter { !write || !it.fixable }) {
            problems++
            println("$path:${position(text, finding.offset)}: ${finding.message} [${finding.rule}]")
        }
    }
    return problems
}

/** The line and the column of [offset], from 1. */
private fun position(
    code: String,
    offset: Int,
): String {
    val before = code.substring(0, offset)
    return "${before.count { it == '\n' } + 1}:${offset - before.lastIndexOf('\n')}"
}

/** The rules that change the code: the order, then no `else`. */
private fun rules(
    name: String,
    code: String,
): String {
    val file = parse(name, code)
    // The parser gives a tree for broken code too: a fix of this tree could damage the file.
    PsiTreeUtil
        .findChildOfType(file, PsiErrorElement::class.java)
        ?.let { error("the code does not parse at ${position(code, it.textRange.startOffset)}: ${it.errorDescription}") }
    for (rule in FIX_RULES) rule().run(file, fix = true, findings = mutableListOf())
    return NoElse().run(parse(name, file.text), fix = true)
}
