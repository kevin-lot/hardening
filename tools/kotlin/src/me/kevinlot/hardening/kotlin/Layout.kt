package me.kevinlot.hardening.kotlin

import org.jetbrains.kotlin.com.intellij.psi.PsiComment
import org.jetbrains.kotlin.com.intellij.psi.PsiElement
import org.jetbrains.kotlin.com.intellij.psi.PsiFile
import org.jetbrains.kotlin.com.intellij.psi.PsiWhiteSpace
import org.jetbrains.kotlin.com.intellij.psi.util.PsiTreeUtil
import org.jetbrains.kotlin.lexer.KtTokens
import org.jetbrains.kotlin.psi.KtAnnotationEntry
import org.jetbrains.kotlin.psi.KtArrayAccessExpression
import org.jetbrains.kotlin.psi.KtBinaryExpression
import org.jetbrains.kotlin.psi.KtBlockExpression
import org.jetbrains.kotlin.psi.KtCallElement
import org.jetbrains.kotlin.psi.KtCallExpression
import org.jetbrains.kotlin.psi.KtClassBody
import org.jetbrains.kotlin.psi.KtClassOrObject
import org.jetbrains.kotlin.psi.KtConstructor
import org.jetbrains.kotlin.psi.KtDeclaration
import org.jetbrains.kotlin.psi.KtDeclarationWithBody
import org.jetbrains.kotlin.psi.KtEnumEntry
import org.jetbrains.kotlin.psi.KtExpression
import org.jetbrains.kotlin.psi.KtFile
import org.jetbrains.kotlin.psi.KtFunctionLiteral
import org.jetbrains.kotlin.psi.KtIfExpression
import org.jetbrains.kotlin.psi.KtLiteralStringTemplateEntry
import org.jetbrains.kotlin.psi.KtModifierList
import org.jetbrains.kotlin.psi.KtNameReferenceExpression
import org.jetbrains.kotlin.psi.KtNamedFunction
import org.jetbrains.kotlin.psi.KtObjectDeclaration
import org.jetbrains.kotlin.psi.KtOperationReferenceExpression
import org.jetbrains.kotlin.psi.KtParameter
import org.jetbrains.kotlin.psi.KtParameterList
import org.jetbrains.kotlin.psi.KtPostfixExpression
import org.jetbrains.kotlin.psi.KtProperty
import org.jetbrains.kotlin.psi.KtPropertyAccessor
import org.jetbrains.kotlin.psi.KtQualifiedExpression
import org.jetbrains.kotlin.psi.KtReturnExpression
import org.jetbrains.kotlin.psi.KtScriptInitializer
import org.jetbrains.kotlin.psi.KtStringTemplateEntry
import org.jetbrains.kotlin.psi.KtStringTemplateExpression
import org.jetbrains.kotlin.psi.KtSuperExpression
import org.jetbrains.kotlin.psi.KtSuperTypeCallEntry
import org.jetbrains.kotlin.psi.KtThrowExpression
import org.jetbrains.kotlin.psi.KtTypeParameter
import org.jetbrains.kotlin.psi.KtValueArgument
import org.jetbrains.kotlin.psi.KtValueArgumentList

/** The most rounds of the layout: a call gets its place before the calls in its arguments. */
private const val MAX_ROUNDS = 100

/** The longest call, with its callback, and the longest function with `=` that stay on one line. */
private const val MAX_WIDTH = 140

private val CLOSERS = setOf(KtTokens.GT, KtTokens.RBRACKET, KtTokens.RPAR)

/** A directive for a tool, not text for the reader: it stays on its line. jbang reads `///usr/bin/env` and `//DEPS`. */
val DIRECTIVE = Regex("^(//\\s*(@formatter:|hardening-rule: |noinspection )|///usr/bin/env |//[A-Z][A-Z_]+ )")

private val EQUALS = setOf(KtTokens.DIVEQ, KtTokens.EQ, KtTokens.MINUSEQ, KtTokens.MULTEQ, KtTokens.PERCEQ, KtTokens.PLUSEQ)

/** The nodes whose items have commas, and where Kotlin permits a trailing comma. */
private val LISTS = setOf(
    "COLLECTION_LITERAL_EXPRESSION",
    "DESTRUCTURING_DECLARATION",
    "INDICES",
    "TYPE_ARGUMENT_LIST",
    "TYPE_PARAMETER_LIST",
    "VALUE_ARGUMENT_LIST",
    "VALUE_PARAMETER_LIST",
)

/** The operators that start a line when their expression is cut. Only a `+` there needs parentheses: else it starts a new statement. */
private val OPERATORS = setOf(KtTokens.ANDAND, KtTokens.OROR, KtTokens.PLUS)

/** The id of the layout, for the rules that run. */
val LAYOUT = RuleName("kotlin_layout")

/** A text to put in the place of a range. An empty range is an insertion. */
private data class Edit(
    val end: Int,
    val start: Int,
    val text: String,
)

/** An operator and the code on its two sides. */
private data class Operation(
    val left: KtExpression,
    val operator: KtOperationReferenceExpression,
    val right: KtExpression,
)

/** The layout of [code], once no rule changes it. What no rule names stays as the author wrote it. */
// hardening-rule: kotlin-layout
fun layout(code: String): String {
    var current = code
    repeat(MAX_ROUNDS) {
        val next = apply(current, edits(current))
        if (next == current) return current
        current = next
    }
    error("the layout still changes after $MAX_ROUNDS rounds")
}

/** Each annotation of a declaration goes on its own line. The annotations of a parameter, of a type or of an expression stay. */
private fun annotationLines(
    code: String,
    file: KtFile,
): List<Edit> {
    return PsiTreeUtil
        .findChildrenOfType(file, KtAnnotationEntry::class.java)
        .filter { isOnDeclaration(it) && startsLine(code, it.parent.textRange.startOffset) }
        .mapNotNull { lineBreak(after = it, text = "\n" + indent(code, it.textRange.startOffset)) }
}

/** Applies [edits] from the end, so that the next offsets do not move. */
private fun apply(
    code: String,
    edits: List<Edit>,
): String {
    val out = StringBuilder(code)
    for (edit in edits.sortedByDescending { it.start }) out.replace(edit.start, edit.end, edit.text)
    return out.toString()
}

/** Each argument of [call] goes on its own line, and the lines of an argument move with it. */
private fun argumentLines(
    code: String,
    call: KtCallElement,
): List<Edit> {
    val list = call.valueArgumentList ?: return emptyList()
    val open = list.leftParenthesis ?: return emptyList()
    val close = list.rightParenthesis ?: return emptyList()
    val outer = indent(code, open.textRange.startOffset)
    val lines = list
        .arguments
        .flatMap { argument ->
            val line = lineBreak(after = previousCode(argument), text = "\n$outer    ") ?: return@flatMap emptyList()
            val moved = outer.length + 4 - indent(code, argument.textRange.startOffset).length
            listOf(line) + shift(argument, moved)
        }
    return lines + listOfNotNull(lineBreak(after = previousCode(close), text = "\n$outer"))
}

/** The body of [function] in a block. The line break after a `=` that stays is for [expressionBody]. */
private fun blockBody(
    body: KtExpression,
    code: String,
    start: Int,
    word: String,
): List<Edit> {
    val outer = indent(code, start)
    val moved = outer.length + 4 - indent(code, body.textRange.startOffset).length
    val open = Edit(end = body.textRange.startOffset, start = start, text = "{\n$outer    $word")
    val close = Edit(end = body.textRange.endOffset, start = body.textRange.endOffset, text = "\n$outer}")
    return listOf(open) + shift(body, moved) + close
}

private fun callEdits(
    code: String,
    call: KtCallElement,
): List<Edit> {
    val hasCut = call
        .valueArgumentList
        ?.arguments
        .orEmpty()
        .any { argument ->
            val value = argument.getArgumentExpression()
            !argument.isNamed() && value != null && isCut(code, value) && !startsLine(code, argument.textRange.startOffset)
        }
    if (isParent(call) || isTooLong(code, call) || hasCut) return argumentLines(code, call)
    return joinedArguments(code, call)
}

/** The edits of the chains and of the calls that are too long, and of the calls that fit on one line. The code inside another one waits. */
private fun callLines(
    code: String,
    file: KtFile,
): List<Edit> {
    val edits = mutableListOf<Edit>()
    var end = 0
    val types = arrayOf(
        KtBinaryExpression::class.java,
        KtCallElement::class.java,
        KtQualifiedExpression::class.java,
        KtStringTemplateExpression::class.java,
    )
    for (element in PsiTreeUtil.findChildrenOfAnyType(file, *types)) {
        if (element.textRange.startOffset < end) continue
        val lines = when {
            element is KtCallElement -> callEdits(code, element)
            element is KtStringTemplateExpression -> stringLines(code, element)
            operations(element).isNotEmpty() -> operatorLines(code, element)
            else -> chainLines(code, element)
        }
        if (lines.isEmpty()) continue
        edits += lines
        end = element.textRange.endOffset
    }
    return edits
}

/** The number of calls of [chain], its first code included. */
private fun chainCalls(chain: PsiElement): Int {
    val links = qualified(chain)
    val head = links.firstOrNull()?.let { receiver(it) } is KtCallExpression
    return links.count { it.selectorExpression is KtCallExpression } + if (head) 1 else 0
}

/** One link of [chain] on each line: when a statement has 2 links or more, and when the chain is too long. */
private fun chainLines(
    code: String,
    chain: PsiElement,
): List<Edit> {
    if (!isStepped(code, chain) && !isLongChain(code, chain)) return emptyList()
    val line = "\n" + indent(code, chain.textRange.startOffset) + "    "
    val links = chainLinks(chain)
    return links.flatMapIndexed { index, link ->
        val edit = lineBreak(after = previousCode(link), text = line) ?: return@flatMapIndexed emptyList()
        val end = links
            .getOrNull(index + 1)
            ?.let { previousCode(it) }
            ?: chain
        listOf(edit) + shift(link, line.length - 1 - indent(code, link.textRange.startOffset).length, end.textRange.endOffset)
    }
}

/** The operators of [chain] that start a line when it is cut: each `?:`, or each link after the name of a class or of a package. */
private fun chainLinks(chain: PsiElement): List<PsiElement> {
    if (chain is KtBinaryExpression) {
        val operators = generateSequence(chain) { it.left as? KtBinaryExpression }.takeWhile { it.operationToken == KtTokens.ELVIS }
        return operators
            .map { it.operationReference }
            .toList()
            .reversed()
    }
    val links = qualified(chain)
    val type = maxOf(constructorIndex(links), links.indexOfLast { isUpper(it.selectorExpression as? KtNameReferenceExpression) })
    val isSuper = links.firstOrNull()?.receiverExpression is KtSuperExpression
    return links
        .drop(if (isSuper) 1 else type + 1)
        .map { it.operationTokenNode.psi }
}

/** The place in [links] of a constructor after the name of its package or of its class, as `java.util.Properties()`, or -1. */
private fun constructorIndex(links: List<KtQualifiedExpression>): Int {
    val index = links.indexOfFirst { it.selectorExpression is KtCallExpression }
    val call = links.getOrNull(index)?.selectorExpression as? KtCallExpression
    return if (isUpper(call?.calleeExpression) && receiver(links.first()) is KtNameReferenceExpression) index else -1
}

/** The edits of one round. The calls wait for the other rules: their edits can touch the same line breaks. */
private fun edits(code: String): List<Edit> {
    val file = parse("layout.kts", code)
    val spaces = tabSpaces(file)
    if (spaces.isNotEmpty()) return spaces
    val vertical = PsiTreeUtil
        .findChildrenOfType(file, KtParameterList::class.java)
        .filter { isVertical(it) }
    // The commas come last: at the same offset, the last edit goes before the line break.
    val edits = annotationLines(code, file) + vertical.flatMap { parameterLines(code, it) } + trailingCommas(code, file, vertical)
    if (edits.isNotEmpty()) return edits
    val blocks = lambdaLines(code, file)
    if (blocks.isNotEmpty()) return blocks
    val ends = enumEnds(code, file)
    if (ends.isNotEmpty()) return ends
    val parents = PsiTreeUtil
        .findChildrenOfType(file, KtClassOrObject::class.java)
        .flatMap { parentLine(code, it) }
    if (parents.isNotEmpty()) return parents
    val bodies = expressionBodies(code, file)
    if (bodies.isNotEmpty()) return bodies
    val values = valueLines(code, file)
    if (values.isNotEmpty()) return values
    return callLines(code, file)
}

/** The `;` after the last entry of an enum goes on its own line, after the comma. The entries on one line keep it. */
private fun enumEnds(
    code: String,
    file: KtFile,
): List<Edit> {
    return PsiTreeUtil
        .findChildrenOfType(file, KtClassBody::class.java)
        .mapNotNull { body ->
            val entry = body
                .children
                .filterIsInstance<KtEnumEntry>()
                .lastOrNull()
                ?: return@mapNotNull null
            val end = leaves(body)
                .firstOrNull { it.node.elementType == KtTokens.SEMICOLON && isEnumEnd(entry, it) }
                ?: return@mapNotNull null
            val last = previousCode(end)
            val start = last.textRange.endOffset
            val line = "\n" + indent(code, entry.textRange.startOffset)
            if (!startsLine(code, entry.textRange.startOffset) || nextCode(end) == body.rBrace) return@mapNotNull null
            if (code.substring(start, end.textRange.startOffset).isNotBlank()) return@mapNotNull null
            if (last.text == "," && startsLine(code, end.textRange.startOffset)) return@mapNotNull null
            Edit(end = end.textRange.startOffset, start = start, text = if (last.text == ",") line else ",$line")
        }
}

/** The edits of the functions and of the accessors with `=`. Those inside another one wait: their place changes. */
private fun expressionBodies(
    code: String,
    file: KtFile,
): List<Edit> {
    val edits = mutableListOf<Edit>()
    var end = 0
    for (function in PsiTreeUtil.findChildrenOfType(file, KtDeclarationWithBody::class.java)) {
        if (function.textRange.startOffset < end) continue
        val lines = expressionBody(code, function)
        if (lines.isEmpty()) continue
        edits += lines
        end = function.textRange.endOffset
    }
    return edits
}

/** A body that is too long for one line goes in a block, when the text tells if it gives a value. Else it starts on the line of its `=`. */
private fun expressionBody(
    code: String,
    function: KtDeclarationWithBody,
): List<Edit> {
    val equals = function.equalsToken ?: return emptyList()
    val body = function.bodyExpression ?: return emptyList()
    val start = equals.textRange.startOffset
    if (code.substring(equals.textRange.endOffset, body.textRange.startOffset).isNotBlank()) return emptyList()
    val lineStart = code.lastIndexOf('\n', start) + 1 + indent(code, start).length
    val word = returnWord(function)
    val isLong = lineLength(code, function.containingFile, lineStart, function.textRange.endOffset) > MAX_WIDTH
    // Kotlin reads the annotation in `return @Suppress("x") a` as a label.
    val isAnnotated = code[body.textRange.startOffset] == '@'
    // Without a `return`, the `if` is a statement, and the rule no_else refuses its `else`.
    val isElse = word == "" && (body as? KtIfExpression)?.`else` != null
    if (isLong && word != null && !isAnnotated && !isElse) return blockBody(body, code, start, word)
    return valueLine(code, equals, body)
}

private fun inComment(leaf: PsiElement): Boolean = PsiTreeUtil.getParentOfType(leaf, PsiComment::class.java, false) != null

/** The spaces at the start of the line of [offset]. */
private fun indent(
    code: String,
    offset: Int,
): String = code.substring(code.lastIndexOf('\n', offset - 1) + 1).takeWhile { it == ' ' }

private fun isChain(element: PsiElement): Boolean {
    return chainLinks(element).isNotEmpty() && (element is KtBinaryExpression || chainCalls(element) > 1)
}

/** Whether [element] has a line break next to one of its [OPERATORS]. */
private fun isCut(
    code: String,
    element: PsiElement,
): Boolean = operations(element).any { '\n' in operatorGap(code, it) }

/** A chain, an expression with [OPERATORS], or a call with more arguments, that is cut when it is too long: its first line is then short. */
private fun isCuttable(value: PsiElement): Boolean {
    if (isOneLine(value) && isChain(value)) return true
    if (operations(value).isNotEmpty() && '\n' !in value.text) return true
    val call = ((value as? KtQualifiedExpression)?.selectorExpression ?: value) as? KtCallExpression ?: return false
    return call.valueArguments.size > 1 && call.valueArgumentList?.arguments.orEmpty().isNotEmpty() && '\n' !in value.text
}

/** A class or an object with a name. An `object : A(b) {}` in the code is an expression, and an entry of an enum is a value. */
private fun isDeclared(owner: KtClassOrObject?): Boolean {
    if (owner == null || owner is KtEnumEntry) return false
    return (owner as? KtObjectDeclaration)?.isObjectLiteral() != true
}

/** The `;` that closes the list of [entry]: the parser puts it in the entry or just after it. */
private fun isEnumEnd(
    entry: KtEnumEntry,
    leaf: PsiElement,
): Boolean = leaf.textRange.startOffset > entry.textRange.startOffset && (leaf.parent == entry || leaf.parent == entry.parent)

private fun isJoinable(list: KtValueArgumentList): Boolean {
    return list.arguments.isNotEmpty()
        && list.arguments.none { '\n' in it.text }
        && leaves(list, list.textRange.endOffset).none { inComment(it) }
}

/** Whether [element] is over [MAX_WIDTH] on its line: a statement, a value after a `=` or a `return`, or a condition. */
private fun isLong(
    code: String,
    element: PsiElement,
): Boolean {
    val before = previousCode(element)
    val start = element.textRange.startOffset
    val opens = before.node.elementType in EQUALS + setOf(KtTokens.LPAR, KtTokens.RETURN_KEYWORD)
    if ('\n' in element.text || !(startsLine(code, start) || (opens && element.parent !is KtValueArgument))) return false
    return element.textRange.endOffset - code.lastIndexOf('\n', start) - 1 > MAX_WIDTH
}

/** A chain with 2 calls or more that is over [MAX_WIDTH] on one line, at the start of a line or after a `=` or a `return`. */
private fun isLongChain(
    code: String,
    chain: PsiElement,
): Boolean {
    val start = chain.textRange.startOffset
    val before = previousCode(chain)
    val isFirst = startsLine(code, start) || before.node.elementType in EQUALS || before.node.elementType == KtTokens.RETURN_KEYWORD
    if (!isFirst || !isChain(chain) || !isOneLine(chain)) return false
    return lineLength(code, chain.containingFile, start, chain.textRange.endOffset) > MAX_WIDTH
}

private fun isOnDeclaration(entry: KtAnnotationEntry): Boolean {
    val owner = (entry.parent as? KtModifierList)?.parent
    return owner is KtDeclaration && owner !is KtParameter && owner !is KtTypeParameter
}

/** Whether the only line breaks of [chain] are between its links: a block on more lines keeps the chain as it is. */
private fun isOneLine(chain: PsiElement): Boolean {
    val links = chainLinks(chain).toSet()
    return leaves(chain, chain.textRange.endOffset).none { leaf ->
        val next = PsiTreeUtil.nextLeaf(leaf)
        inComment(leaf) || ('\n' in leaf.text && (leaf !is PsiWhiteSpace || links.none { PsiTreeUtil.isAncestor(it, next ?: leaf, false) }))
    }
}

/** The call of the parent in the declaration of a class: its arguments are always on their own lines. */
private fun isParent(call: KtCallElement): Boolean {
    val owner = call.parent?.parent as? KtClassOrObject
    return call is KtSuperTypeCallEntry && isDeclared(owner) && call.valueArguments.isNotEmpty()
}

/** A statement, or the value of one, that starts its line. The body of a function with `=` is not one: it stays on one line. */
private fun isStatement(
    code: String,
    element: PsiElement,
): Boolean {
    val parent = element.parent
    if (parent is KtBinaryExpression && parent.operationToken == KtTokens.ELVIS && parent.left == element) return isStatement(code, parent)
    if (parent is KtBlockExpression || parent is KtScriptInitializer) return startsLine(code, element.textRange.startOffset)
    val isValue = parent is KtProperty || parent is KtReturnExpression || (parent as? KtBinaryExpression)?.operationToken in EQUALS
    return isValue && element == parent.lastChild && startsLine(code, parent.textRange.startOffset)
}

/** A statement whose chain has 2 links or more, with a call. Before a `?:` that starts a line, a chain of 2 calls is enough. */
private fun isStepped(
    code: String,
    element: PsiElement,
): Boolean {
    if (!isStatement(code, element)) return false
    val first = generateSequence(element) { (it as? KtBinaryExpression)?.takeIf { chainLinks(it).isNotEmpty() }?.left }.last()
    val next = nextCode(PsiTreeUtil.lastChild(first))
    if (next?.node?.elementType == KtTokens.ELVIS && startsLine(code, next.textRange.startOffset) && isChain(first)) return true
    return chainLinks(first).size > 1 && qualified(first).any { it.selectorExpression is KtCallExpression }
}

/** A call with 2 arguments or more, the callback too, that is over [MAX_WIDTH] when it is on one line. A string stays on its line. */
private fun isTooLong(
    code: String,
    call: KtCallElement,
): Boolean {
    if (call is KtAnnotationEntry || call.valueArguments.size < 2) return false
    if (PsiTreeUtil.getParentOfType(call, KtStringTemplateEntry::class.java) != null) return false
    return lineLength(code, call.containingFile, call.textRange.startOffset, call.textRange.endOffset) > MAX_WIDTH
}

private fun isUpper(name: PsiElement?): Boolean = name?.text?.first()?.isUpperCase() == true

/** A constructor with a parameter, and a function with 2 parameters or more, have one parameter on each line. */
private fun isVertical(list: KtParameterList): Boolean {
    if (list.parent is KtConstructor<*>) return list.parameters.isNotEmpty()
    return list.parent is KtNamedFunction && list.parameters.size > 1
}

/** The arguments of [call] on one line, when the full line fits. An argument on more lines and a comment keep the list as it is. */
private fun joinedArguments(
    code: String,
    call: KtCallElement,
): List<Edit> {
    val list = call.valueArgumentList ?: return emptyList()
    if (call is KtAnnotationEntry || '\n' !in list.text || !isJoinable(list)) return emptyList()
    val end = call.textRange.endOffset
    val rest = code
        .substring(end)
        .substringBefore('\n')
        .length
    if (lineLength(code, call.containingFile, call.textRange.startOffset, end) + rest > MAX_WIDTH) return emptyList()
    val text = list
        .arguments
        .joinToString(postfix = ")", prefix = "(") { it.text }
    return listOf(Edit(end = list.textRange.endOffset, start = list.textRange.startOffset, text = text))
}

/** A block of a call with one statement goes on one line, when the line fits. */
private fun lambdaLines(
    code: String,
    file: KtFile,
): List<Edit> {
    val edits = mutableListOf<Edit>()
    for (block in PsiTreeUtil.findChildrenOfType(file, KtFunctionLiteral::class.java)) {
        val statement = block
            .bodyExpression
            ?.statements
            ?.singleOrNull()
            ?: continue
        val close = block.rBrace ?: continue
        val open = block.arrow ?: block.lBrace
        val range = block.textRange
        val body = statement.textRange
        val before = code.substring(range.startOffset, open.textRange.endOffset)
        val gaps = code.substring(open.textRange.endOffset, body.startOffset) + code.substring(body.endOffset, close.textRange.startOffset)
        if (statement is KtDeclaration || '\n' in before + statement.text || '\n' !in gaps || gaps.isNotBlank()) continue
        val column = range.startOffset - code.lastIndexOf('\n', range.startOffset) - 1
        val rest = code
            .substring(range.endOffset)
            .substringBefore('\n')
        if (column + before.length + statement.textLength + rest.length + 3 > MAX_WIDTH) continue
        edits += Edit(end = body.startOffset, start = open.textRange.endOffset, text = " ")
        edits += Edit(end = close.textRange.startOffset, start = body.endOffset, text = " ")
    }
    return edits
}

private fun leaves(root: PsiElement): Sequence<PsiElement> = generateSequence(PsiTreeUtil.firstChild(root)) { PsiTreeUtil.nextLeaf(it) }

private fun leaves(
    root: PsiElement,
    end: Int,
): Sequence<PsiElement> = leaves(root).takeWhile { it.textRange.startOffset < end }

/** The length of [leaf] when its code is on one line, without a trailing comma. The text of a string counts as it is. */
private fun length(leaf: PsiElement): Int {
    val closers = setOf(")", "]")
    if (leaf.node.elementType == KtTokens.COMMA && nextCode(leaf)?.text in closers) return 0
    if (leaf !is PsiWhiteSpace || '\n' !in leaf.text) return leaf.textLength
    if (PsiTreeUtil.prevLeaf(leaf)?.text in setOf("(", "[") || PsiTreeUtil.nextLeaf(leaf)?.text in closers + setOf(".", "?.")) return 0
    return 1
}

/** Puts [text] between [after] and the next code. A comment there keeps its place. */
private fun lineBreak(
    after: PsiElement,
    text: String,
): Edit? {
    val offset = after.textRange.endOffset
    val next = PsiTreeUtil.nextLeaf(after) ?: return null
    if (inComment(next)) return null
    if (next !is PsiWhiteSpace) return Edit(end = offset, start = offset, text = text)
    val following = PsiTreeUtil.nextLeaf(next)
    if (next.text == text || following == null || inComment(following)) return null
    return Edit(end = next.textRange.endOffset, start = offset, text = text)
}

/** The end column of the code from [start] to [end], when it is on one line. It is the same before and after a fix. */
private fun lineLength(
    code: String,
    file: PsiFile,
    start: Int,
    end: Int,
): Int {
    val first = file.findElementAt(start) ?: return 0
    val leaves = generateSequence(first) { PsiTreeUtil.nextLeaf(it) }.takeWhile { it.textRange.startOffset < end }
    return start - code.lastIndexOf('\n', start - 1) - 1 + leaves.sumOf { length(it) }
}

private fun nextCode(leaf: PsiElement): PsiElement? {
    return generateSequence(PsiTreeUtil.nextLeaf(leaf)) { PsiTreeUtil.nextLeaf(it) }.firstOrNull { it !is PsiWhiteSpace && !inComment(it) }
}

/** The two sides of [expression]: one is absent only in code that does not parse. */
private fun operation(expression: KtBinaryExpression): Operation? {
    val left = expression.left ?: return null
    val right = expression.right ?: return null
    return Operation(left, expression.operationReference, right)
}

/** The operations of [element] with the same operator of [OPERATORS], from the first one. Empty for the start of a longer expression. */
private fun operations(element: PsiElement): List<Operation> {
    val last = (element as? KtBinaryExpression)?.takeIf { it.operationToken in OPERATORS } ?: return emptyList()
    val parent = last.parent as? KtBinaryExpression
    if (parent?.operationToken == last.operationToken && parent.left == last) return emptyList()
    return generateSequence(last) { it.left as? KtBinaryExpression }
        .takeWhile { it.operationToken == last.operationToken }
        .mapNotNull { operation(it) }
        .toList()
        .reversed()
}

/** The code between the two sides of [operation]. */
private fun operatorGap(
    code: String,
    operation: Operation,
): String = code.substring(operation.left.textRange.endOffset, operation.right.textRange.startOffset)

/** Each operator of [element] starts a line, in parentheses for a `+`, when it is cut or too long. A comment next to an operator keeps it as it is. */
private fun operatorLines(
    code: String,
    element: PsiElement,
): List<Edit> {
    val operations = operations(element)
    if (!isCut(code, element) && !isLong(code, element)) return emptyList()
    if (PsiTreeUtil.getParentOfType(element, KtStringTemplateEntry::class.java) != null) return emptyList()
    if (operations.any { operatorGap(code, it).trim() != it.operator.text }) return emptyList()
    val range = element.textRange
    val open = previousCode(element)
    val close = nextCode(PsiTreeUtil.lastChild(element))
    val argument = element.parent as? KtValueArgument
    val isArgument = argument?.isNamed() == false && startsLine(code, range.startOffset)
    val hasParentheses = open.node.elementType == KtTokens.LPAR && close?.node?.elementType == KtTokens.RPAR
    val outer = indent(code, if (hasParentheses) open.textRange.startOffset else range.startOffset)
    val inner = if (isArgument) outer else "$outer    "
    val isWrapped = !isArgument && !hasParentheses && operations.first().operator.text == "+"
    val edits = mutableListOf<Edit>()
    if (!isArgument && hasParentheses) {
        edits += listOfNotNull(lineBreak(after = open, text = "\n$inner"), lineBreak(after = previousCode(close), text = "\n$outer"))
    }
    if (isWrapped) {
        edits += Edit(end = range.startOffset, start = range.startOffset, text = "(\n$inner")
        edits += Edit(end = range.endOffset, start = range.endOffset, text = "\n$outer)")
    }
    for (operation in operations) {
        val text = "\n$inner${operation.operator.text} "
        edits += Edit(end = operation.right.textRange.startOffset, start = operation.left.textRange.endOffset, text = text)
    }
    val first = operations
        .first()
        .left
        .takeIf { isWrapped || hasParentheses }
    for (side in listOfNotNull(first) + operations.map { it.right }) {
        edits += shift(side, inner.length - indent(code, side.textRange.startOffset).length)
    }
    return edits.filter { code.substring(it.start, it.end) != it.text }
}

/** Each parameter of [list] goes on its own line, and the parenthesis too. */
private fun parameterLines(
    code: String,
    list: KtParameterList,
): List<Edit> {
    val open = list.leftParenthesis ?: return emptyList()
    val close = list.rightParenthesis ?: return emptyList()
    val outer = "\n" + indent(code, open.textRange.startOffset)
    val last = previousCode(close)
    val commas = list
        .node
        .getChildren(null)
        .filter { it.elementType == KtTokens.COMMA }
        .map { it.psi }
    val lines = (listOf(open) + commas)
        .filter { it != last }
        .mapNotNull { lineBreak(after = it, text = "$outer    ") }
    return lines + listOfNotNull(lineBreak(after = last, text = outer))
}

/** The parents of [owner] follow each other on the line of the colon, when the lines fit. */
private fun parentLine(
    code: String,
    owner: KtClassOrObject,
): List<Edit> {
    val list = owner.getSuperTypeList() ?: return emptyList()
    val colon = owner.getColon() ?: return emptyList()
    if (!isDeclared(owner) || leaves(list, list.textRange.endOffset).any { inComment(it) }) return emptyList()
    val outer = indent(code, colon.textRange.startOffset).length
    val edits = list
        .entries
        .flatMap { entry ->
            val space = PsiTreeUtil.prevLeaf(entry) as? PsiWhiteSpace
            if (space == null || '\n' !in space.text) return@flatMap emptyList()
            val moved = outer - indent(code, entry.textRange.startOffset).length
            listOf(Edit(end = space.textRange.endOffset, start = space.textRange.startOffset, text = " ")) + shift(entry, moved)
        }
    val start = code.lastIndexOf('\n', colon.textRange.startOffset) + 1
    val end = list.textRange.endOffset
    val rest = code
        .substring(end)
        .substringBefore('\n')
    val header = apply(code.substring(start, end) + rest, edits.map { it.copy(end = it.end - start, start = it.start - start) })
    if (header.lines().any { it.length > MAX_WIDTH }) return emptyList()
    return edits
}

private fun previousCode(leaf: PsiElement): PsiElement {
    return generateSequence(PsiTreeUtil.prevLeaf(leaf)) { PsiTreeUtil.prevLeaf(it) }.first { it !is PsiWhiteSpace && !inComment(it) }
}

/** The links of [chain], from the first one. */
private fun qualified(chain: PsiElement): List<KtQualifiedExpression> {
    return generateSequence(chain as? KtQualifiedExpression) { receiver(it) as? KtQualifiedExpression }
        .toList()
        .reversed()
}

/** The code before the dot of [link], without its `!!` and its indices. */
private fun receiver(link: KtQualifiedExpression): KtExpression {
    var receiver = link.receiverExpression
    while (true) {
        val inner = (receiver as? KtPostfixExpression)?.baseExpression ?: (receiver as? KtArrayAccessExpression)?.arrayExpression
        receiver = inner ?: return receiver
    }
}

/** The start of the statement in the block of [function], or null when only its type, which is not in the text, can tell it. */
private fun returnWord(function: KtDeclarationWithBody): String? {
    val accessor = function as? KtPropertyAccessor
    if (accessor?.isSetter == true || function.bodyExpression is KtThrowExpression) return ""
    val type = accessor?.property?.typeReference?.text ?: (function as? KtNamedFunction)?.typeReference?.text
    // JUnit refuses a test that gives a value.
    if (type == null && (function as? KtNamedFunction)?.annotationEntries.orEmpty().any { it.shortName?.asString() == "Test" }) return ""
    if (type == null) return null
    if (type == "Nothing" || type == "Unit") return ""
    return "return "
}

/** Moves the lines of [element] after the first one by [spaces]. The text of a string stays. */
private fun shift(
    element: PsiElement,
    spaces: Int,
    end: Int = element.textRange.endOffset,
): List<Edit> {
    return leaves(element, end)
        .filter { it is PsiWhiteSpace && '\n' in it.text }
        .map {
            val width = it.text.substringAfterLast('\n').length + spaces
            val text = it.text.substringBeforeLast('\n') + "\n" + " ".repeat(maxOf(0, width))
            Edit(end = it.textRange.endOffset, start = it.textRange.startOffset, text = text)
        }
        .toList()
}

/** True when only spaces come before [offset] in its line. */
private fun startsLine(
    code: String,
    offset: Int,
): Boolean = code.substring(code.lastIndexOf('\n', offset - 1) + 1, offset).isBlank()

/** The offsets where [string] can be cut: after a space or a `\\n`, and not at its end. */
private fun stringCuts(string: KtStringTemplateExpression): List<Int> {
    val cuts = string
        .entries
        .flatMap { entry ->
            val start = entry.textRange.startOffset
            when {
                entry is KtLiteralStringTemplateEntry -> entry.text.indices.filter { entry.text[it] == ' ' }.map { start + it + 1 }
                entry.text == "\\n" -> listOf(entry.textRange.endOffset)
                else -> emptyList()
            }
        }
    return cuts.filter { it < string.textRange.endOffset - 1 }
}

/** A string that is too long for a line of its own is cut in parts, with a `+`. [operatorLines] then gives them their place. */
private fun stringLines(
    code: String,
    string: KtStringTemplateExpression,
): List<Edit> {
    val range = string.textRange
    if (!string.text.startsWith('"') || string.text.startsWith("\"\"\"")) return emptyList()
    if (PsiTreeUtil.getParentOfType(string, KtStringTemplateEntry::class.java) != null) return emptyList()
    val parent = string.parent
    val isArgument = parent is KtValueArgument && !parent.isNamed()
    // A `+` after a list adds an item: a part can be alone only after another string.
    val first = generateSequence(parent as? KtBinaryExpression) { it.left as? KtBinaryExpression }
        .lastOrNull()
        ?.left
    val isPart = (parent as? KtBinaryExpression)?.operationToken == KtTokens.PLUS && first is KtStringTemplateExpression
    val isPlaced = startsLine(code, range.startOffset) || previousCode(string).node.elementType == KtTokens.PLUS
    val indent = indent(code, range.startOffset).length + if (isPlaced) 0 else 4
    // The code around a part: `+ "`, `"` and a comma.
    val width = MAX_WIDTH - indent - 5
    if (range.length - 2 <= width) return emptyList()
    val ends = mutableListOf<Int>()
    var start = range.startOffset + 1
    val cuts = stringCuts(string)
    while (range.endOffset - 1 - start > width) {
        val next = cuts.lastOrNull { it > start && it - start <= width } ?: cuts.firstOrNull { it > start } ?: break
        ends += next
        start = next
    }
    if (ends.isEmpty()) return emptyList()
    val edits = ends.map { Edit(end = it, start = it, text = "\" +\n${" ".repeat(indent)}\"") }
    if (isArgument || isPart) return edits
    return (
        listOf(Edit(end = range.startOffset, start = range.startOffset, text = "("))
        + edits
        + Edit(end = range.endOffset, start = range.endOffset, text = ")")
    )
}

/** 4 spaces in the place of each tab between the code. A tab in a string or in the text of a comment stays. */
private fun tabSpaces(file: KtFile): List<Edit> {
    return leaves(file)
        .filter { it is PsiWhiteSpace && '\t' in it.text }
        .map { Edit(end = it.textRange.endOffset, start = it.textRange.startOffset, text = it.text.replace("\t", "    ")) }
        .toList()
}

/** A list on more lines ends with a comma: a list whose closing token starts a line, a [vertical] list, and the entries of an enum. */
private fun trailingCommas(
    code: String,
    file: KtFile,
    vertical: List<KtParameterList>,
): List<Edit> {
    val closers = leaves(file).filter { it.node.elementType in CLOSERS && it.parent.node.elementType.toString() in LISTS }
    val cut = closers.filter { it.parent in vertical || startsLine(code, it.textRange.startOffset) }
    val enums = PsiTreeUtil
        .findChildrenOfType(file, KtClassBody::class.java)
        .filter { body -> body.children.lastOrNull { it !is PsiComment } is KtEnumEntry }
        .mapNotNull { it.rBrace }
        .filter { startsLine(code, it.textRange.startOffset) }
    return (cut + enums)
        .map { previousCode(it) }
        .filter { it.text !in setOf(",", ";", "(", "[", "<", "{") }
        .map { Edit(end = it.textRange.endOffset, start = it.textRange.endOffset, text = ",") }
        .toList()
}

/** Puts [value] on the line of [equals], when its first line fits there or when its arguments can go on their own lines. */
private fun valueLine(
    code: String,
    equals: PsiElement,
    value: PsiElement,
): List<Edit> {
    val end = equals.textRange.endOffset
    val start = value.textRange.startOffset
    val gap = code.substring(end, start)
    if (gap.isNotBlank() || '\n' !in gap) return emptyList()
    val firstLine = code
        .substring(start)
        .substringBefore('\n')
        .length
    val column = end - code.lastIndexOf('\n', end - 1) - 1
    // The value is cut only when it is too long itself, without the code after it.
    val isCut = isStepped(code, value) || (isCuttable(value) && column + 1 + value.textLength > MAX_WIDTH)
    if (column + 1 + firstLine > MAX_WIDTH && !isCut) return emptyList()
    return listOf(Edit(end = start, start = end, text = " ")) + shift(value, indent(code, end).length - indent(code, start).length)
}

/** The edits of the values after a `=`: a property, an assignment, a default or a named argument. A value inside another one waits. */
private fun valueLines(
    code: String,
    file: KtFile,
): List<Edit> {
    val edits = mutableListOf<Edit>()
    var end = 0
    for (equals in leaves(file).filter { it.node.elementType in EQUALS && it.parent !is KtDeclarationWithBody }) {
        if (equals.textRange.startOffset < end) continue
        val operator = equals.parent as? KtOperationReferenceExpression ?: equals
        val value = PsiTreeUtil.skipWhitespacesForward(operator) ?: continue
        val lines = valueLine(code, equals, value)
        if (lines.isEmpty()) continue
        edits += lines
        end = value.textRange.endOffset
    }
    return edits
}
