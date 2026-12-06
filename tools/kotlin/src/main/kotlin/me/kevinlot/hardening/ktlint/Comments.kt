package me.kevinlot.hardening.ktlint

import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.com.intellij.psi.PsiComment
import org.jetbrains.kotlin.com.intellij.psi.PsiWhiteSpace

/**
 * The comment lines just above [node], with the whitespace between them: no blank line, and no code before them on
 * their line. A fix moves them with [node].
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
