package me.kevinlot.hardening.kotlin

import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.com.intellij.psi.PsiComment
import org.jetbrains.kotlin.com.intellij.psi.PsiWhiteSpace
import org.jetbrains.kotlin.com.intellij.psi.impl.source.tree.LeafElement
import org.jetbrains.kotlin.psi.KtNamedFunction
import org.jetbrains.kotlin.psi.KtProperty

/**
 * Whether the fix can move [items]: each one starts a line, and no comment is apart from an item, like a section title, which would stay in
 * its place.
 */
fun canReorder(items: List<ASTNode>): Boolean {
    if (items.drop(1).any { lineBreaksBefore(leadingComments(it).firstOrNull() ?: it) == 0 }) return false
    return items.none { item ->
        val first = leadingComments(item).firstOrNull() ?: item
        var previous = first.treePrev
        while (previous?.psi is PsiWhiteSpace) previous = previous.treePrev
        previous?.psi is PsiComment
    }
}

/** Whether [node] is an extension function, like `fun String.slug()`. */
fun isExtension(node: ASTNode): Boolean {
    return (node.psi as? KtNamedFunction)?.receiverTypeReference != null
}

/**
 * The comment lines just above [node], with the whitespace between them: no blank line, and no code before them on their line. A fix moves
 * them with [node].
 */
fun leadingComments(node: ASTNode): List<ASTNode> {
    val nodes = mutableListOf<ASTNode>()
    var whitespace = node.treePrev
    while (whitespace?.psi is PsiWhiteSpace && whitespace.text.count { it == '\n' } == 1) {
        val comment = whitespace.treePrev
        if (comment?.psi !is PsiComment) break
        val before = comment.treePrev
        if (before != null && (before.psi !is PsiWhiteSpace || '\n' !in before.text)) break
        nodes.add(0, whitespace)
        nodes.add(0, comment)
        whitespace = before
    }
    return nodes
}

/**
 * Puts a copy of each of [sorted], with its comment lines, in the place of the item of [items] at its index. A blank line separates the
 * groups. In a [group], short properties stay together, and former neighbours keep their gap.
 */
fun reorder(
    parent: ASTNode,
    items: List<ASTNode>,
    sorted: List<ASTNode>,
    group: (ASTNode) -> Any = { 0 },
) {
    val leadings = items.associateWith { leadingComments(it) }
    val close = items
        .zipWithNext()
        .filter { (_, b) -> lineBreaksBefore(leadings.getValue(b).firstOrNull() ?: b) < 2 }
        .map { it.toList().toSet() }
    val copies = sorted.map { item -> leadings.getValue(item).map { it.clone() as ASTNode } to item.clone() as ASTNode }
    items.forEachIndexed { index, item ->
        leadings
            .getValue(item)
            .forEach { parent.removeChild(it) }
        val (comments, copy) = copies[index]
        comments.forEach { parent.addChild(it, item) }
        parent.replaceChild(item, copy)
    }
    for (index in 1 until copies.size) {
        val (comments, copy) = copies[index]
        val first = comments.firstOrNull() ?: copy
        val whitespace = first.treePrev as? LeafElement ?: continue
        if (whitespace.psi !is PsiWhiteSpace || whitespace.treePrev != copies[index - 1].second) continue
        val (previous, item) = sorted[index - 1] to sorted[index]
        val short = isShortProperty(copy) && comments.isEmpty() && isShortProperty(copies[index - 1].second)
        val neighbours = kotlin.math.abs(items.indexOf(previous) - items.indexOf(item)) == 1
        val tight = short && group(previous) == group(item) && (!neighbours || setOf(previous, item) in close)
        val lines = if (tight) 1 else 2
        whitespace.rawReplaceWithText("\n".repeat(lines) + whitespace.text.substringAfterLast('\n'))
    }
}

/** Whether [node] is a property on one line: only such properties can follow each other without a blank line. */
private fun isShortProperty(node: ASTNode): Boolean {
    return node.psi is KtProperty && '\n' !in node.text
}

/** The number of line breaks in the whitespace just before [node]. */
private fun lineBreaksBefore(node: ASTNode): Int {
    val whitespace = node
        .treePrev
        ?.takeIf { it.psi is PsiWhiteSpace }
        ?: return 0
    return whitespace
        .text
        .count { it == '\n' }
}
