package me.kevinlot.hardening.kotlin.rules

import me.kevinlot.hardening.kotlin.DIRECTIVE
import me.kevinlot.hardening.kotlin.Edit
import me.kevinlot.hardening.kotlin.Finding
import me.kevinlot.hardening.kotlin.LineWidth
import me.kevinlot.hardening.kotlin.RuleName
import me.kevinlot.hardening.kotlin.TextRule
import me.kevinlot.hardening.kotlin.applyEdits
import me.kevinlot.hardening.kotlin.isSuppressed
import org.jetbrains.kotlin.com.intellij.psi.PsiComment
import org.jetbrains.kotlin.com.intellij.psi.PsiElement
import org.jetbrains.kotlin.com.intellij.psi.util.PsiTreeUtil
import org.jetbrains.kotlin.psi.KtFile

/** The most lines a comment can have. */
const val MAX_COMMENT_LINES = 2

/** The start of a line that has a meaning in Markdown or in KDoc: a list, a title, a table, a quote, a tag. */
private val MARKER = Regex("^([-*+>] |#+ |\\d+[.)] |[|@])")

/** A comment on one line: its spaces, its start and its text. */
private val ONE_LINE = Regex("^( *)(/\\*\\*?) (\\S.*?) ?\\*/$")

/** The start or the end of a comment on a line: it is not text. */
private val PREFIX = Regex("^(/\\*+|\\*/|\\*|//)\\s?")

val SHORT_COMMENTS = RuleName("short_comments")

/** A line of a comment: what comes before its text, and its text. */
private val TEXT_LINE = Regex("^( *(?://| \\*) )(\\S.*)$")

/**
 * A comment has 2 lines of the width at most. The fix cuts a line that is too long. Checks
 * prompts-export/apply-guidelines-generated/rules/short-comments.md.
 */
// hardening-rule: short-comments
class ShortComments(
    private val width: LineWidth,
) : TextRule {
    override val findings = mutableListOf<Finding>()

    override val ruleName = SHORT_COMMENTS

    @IgnorableReturnValue
    override fun run(
        file: KtFile,
        fix: Boolean,
    ): String {
        findings.clear()
        val text = file.text
        val edits = mutableListOf<Edit>()
        for (block in commentBlocks(file)) {
            val first = block.first()
            if (first.isSuppressed(ruleName)) continue
            val lines = countedLines(block)
            if (lines > MAX_COMMENT_LINES) {
                report(
                    first,
                    fixable = false,
                    message = "This comment has $lines lines; the most is $MAX_COMMENT_LINES",
                )
                continue
            }
            val comment = commentLines(block, text) ?: continue
            val longest = longestLine(comment.lines)
            if (longest <= width.value) continue
            val cut = cutLines(comment.lines)
            report(
                first,
                fixable = cut != null,
                message = "This comment has a line of $longest characters; the most is ${width.value}",
            )
            if (cut == null) continue
            edits += Edit(
                end = block.last().textRange.endOffset,
                start = comment.start,
                text = cut.joinToString("\n"),
            )
        }
        return if (fix) applyEdits(text, edits) else text
    }

    /**
     * [lines] with their text cut at the width, or null when it does not fit in 2 lines or when a cut changes its
     * meaning.
     */
    private fun cutLines(lines: List<String>): List<String>? {
        val oneLine = lines
            .singleOrNull()
            ?.let { ONE_LINE.find(it) }
        if (oneLine != null) {
            val (spaces, start, text) = oneLine.destructured
            val cut = wrap("$spaces * ", text) ?: return null
            return (listOf(spaces + start) + cut + "$spaces */").takeIf { cut.size <= MAX_COMMENT_LINES }
        }
        val texts = lines.filter { TEXT_LINE.matches(it) && !isDirective(it) }
        val parts = texts.map { TEXT_LINE.matchEntire(it)?.destructured ?: return null }
        val prefix = parts
            .firstOrNull()
            ?.component1()
            ?: return null
        val start = lines.indexOf(texts.first())
        // An empty line, a directive or another form between the lines: their text is not one text.
        val isOneText = lines.subList(start, start + texts.size) == texts && parts.all { it.component1() == prefix }
        val others = lines.take(start) + lines.drop(start + texts.size)
        if (!isOneText || others.any { !isDirective(it) && it.trim() !in setOf("/*", "/**", "*/") }) return null
        if (parts.drop(1).any { MARKER.containsMatchIn(it.component2()) }) return null
        val cut = wrap(
            prefix,
            parts.joinToString(" ") { it.component2() },
        ) ?: return null
        return (lines.take(start) + cut + lines.drop(start + texts.size)).takeIf { cut.size <= MAX_COMMENT_LINES }
    }

    /**
     * The length of the longest line of text of [lines]. A line with a word that is too long for one line, as a link,
     * does not count.
     */
    private fun longestLine(lines: List<String>): Int {
        val texts = textLines(lines)
        val start = lines
            .first()
            .takeWhile { it == ' ' }
            .length + 3
        if (texts.any { line -> line.split(' ').any { start + it.length > width.value } }) return 0
        return texts.maxOfOrNull { it.length } ?: 0
    }

    private fun report(
        comment: PsiElement,
        fixable: Boolean,
        message: String,
    ) {
        findings += Finding(
            fixable = fixable,
            message = message,
            offset = comment.textRange.startOffset,
            rule = ruleName.value,
        )
    }

    /** [text] in lines that start with [prefix], or null when a line would start with a sign that has a meaning. */
    private fun wrap(
        prefix: String,
        text: String,
    ): List<String>? {
        if (MARKER.containsMatchIn(text) || "  " in text) return null
        val lines = mutableListOf(prefix)
        for (word in text.split(' ')) {
            val line = lines.last()
            val next = if (line == prefix) line + word else "$line $word"
            if (next.length <= width.value) {
                lines[lines.lastIndex] = next
                continue
            }
            lines += prefix + word
        }
        val starts = lines
            .drop(1)
            .map { it.removePrefix(prefix) + " " }
        if (starts.any { MARKER.containsMatchIn(it) } || lines.any { isDirective(it) }) return null
        return lines
    }
}

/** The lines of a comment, and where they start in the code. */
private data class CommentLines(
    val lines: List<String>,
    val start: Int,
)

/** The comments of the file, in blocks: `//` lines that follow each other. Any other comment is a block of its own. */
fun commentBlocks(file: PsiElement): List<List<PsiComment>> {
    val text = file.text
    val blocks = mutableListOf<MutableList<PsiComment>>()
    for (comment in PsiTreeUtil.collectElementsOfType(file, PsiComment::class.java).sortedBy { it.textOffset }) {
        val previous = blocks
            .lastOrNull()
            ?.last()
        val joins = previous != null
            && isLine(previous, text)
            && isLine(comment, text)
            && line(text, comment.textOffset) == line(text, previous.textOffset) + 1
        if (joins) {
            blocks
                .last()
                .add(comment)
            continue
        }
        blocks.add(mutableListOf(comment))
    }
    return blocks
}

/** The lines of [block] a reader reads: no directive, no code block, no line with only the start or the end. */
fun countedLines(block: List<PsiComment>): Int {
    return textLines(block.flatMap { it.text.lines() }).size
}

/** Whether no code is on the lines of [comment]. The rule line-width has the comment after a code. */
fun isAlone(
    comment: PsiElement,
    text: String,
): Boolean {
    val after = text
        .substring(comment.textRange.endOffset)
        .substringBefore('\n')
    return startsItsLine(comment, text) && after.isBlank()
}

/** The full lines of [block], or null when they have code too. */
private fun commentLines(
    block: List<PsiComment>,
    text: String,
): CommentLines? {
    if (block.any { !isAlone(it, text) }) return null
    val start = text.lastIndexOf(
        '\n',
        block.first().textRange.startOffset - 1,
    ) + 1
    val lines = text
        .substring(start, block.last().textRange.endOffset)
        .lines()
    return CommentLines(lines, start)
}

private fun isDirective(line: String): Boolean {
    return DIRECTIVE.containsMatchIn(line.trim())
}

/** A `//` comment alone on its line. A comment after code explains only that line. */
private fun isLine(
    comment: PsiComment,
    text: String,
): Boolean {
    return comment.text.startsWith("//") && startsItsLine(comment, text)
}

private fun line(
    text: String,
    offset: Int,
): Int {
    return text
        .subSequence(0, offset)
        .count { it == '\n' }
}

private fun startsItsLine(
    comment: PsiElement,
    text: String,
): Boolean {
    val start = comment.textRange.startOffset
    return text
        .substring(
            text.lastIndexOf('\n', start - 1) + 1,
            start,
        )
        .isBlank()
}

/** The lines of a comment without the directives, the code blocks, and the lines with only the start or the end. */
private fun textLines(lines: List<String>): List<String> {
    val texts = mutableListOf<String>()
    var inCode = false
    for (full in lines) {
        val line = full.trim()
        val body = line.replaceFirst(PREFIX, "")
        if (body.startsWith("```")) {
            inCode = !inCode
            continue
        }
        if (inCode || isDirective(line)) continue
        if (body.isEmpty() && (line.startsWith("/*") || line.endsWith("*/"))) continue
        texts += full
    }
    return texts
}
