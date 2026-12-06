package me.kevinlot.hardening.ktlint.rules

import com.pinterest.ktlint.rule.engine.core.api.ElementType
import com.pinterest.ktlint.rule.engine.core.api.ifAutocorrectAllowed
import me.kevinlot.hardening.ktlint.Emit
import me.kevinlot.hardening.ktlint.HardeningRule
import me.kevinlot.hardening.ktlint.leadingComments
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.com.intellij.psi.PsiWhiteSpace
import org.jetbrains.kotlin.com.intellij.psi.impl.source.tree.PsiWhiteSpaceImpl
import org.jetbrains.kotlin.psi.KtDeclaration
import org.jetbrains.kotlin.psi.KtNamedFunction
import org.jetbrains.kotlin.psi.KtObjectDeclaration

/**
 * Checks the rule rules/order.md for the declarations: the functions of a file come before its classes and objects.
 * The companion object is the first declaration of its class, after the entries of an enum.
 */
class DeclarationOrderRule : HardeningRule(id = "hardening:declaration-order") {
    override fun before(
        node: ASTNode,
        emit: Emit,
    ) {
        if (node.elementType == ElementType.FILE) checkFile(node, emit)
        if (node.elementType == ElementType.CLASS_BODY) checkClassBody(node, emit)
    }

    private fun checkClassBody(
        body: ASTNode,
        emit: Emit,
    ) {
        val declarations = body.getChildren(null).filter { it.psi is KtDeclaration && it.elementType != ElementType.ENUM_ENTRY }
        val companion = declarations.firstOrNull { (it.psi as? KtObjectDeclaration)?.isCompanion() == true } ?: return
        val first = declarations.first()
        if (companion == first) return
        emit(companion.startOffset, "The companion object is not the first declaration of its class", true)
            .ifAutocorrectAllowed { move(body, companion, first) }
    }

    private fun checkFile(
        file: ASTNode,
        emit: Emit,
    ) {
        val children = file.getChildren(null)
        val firstClass = children.firstOrNull { isClass(it) } ?: return
        val late = children.dropWhile { it != firstClass }.filter { it.elementType == ElementType.FUN }
        val function = late.firstOrNull() ?: return
        val psi = function.psi as? KtNamedFunction
        val offset = psi?.nameIdentifier?.textOffset ?: function.startOffset
        emit(offset, "The function '${psi?.name.orEmpty()}' comes after a class: the functions of a file come first", true)
            .ifAutocorrectAllowed { late.forEach { move(file, it, firstClass) } }
    }

    private fun isClass(node: ASTNode): Boolean {
        return node.elementType == ElementType.CLASS || node.elementType == ElementType.OBJECT_DECLARATION
    }

    /** Moves [node], with its comment lines, just before [anchor] and its comment lines. */
    private fun move(
        parent: ASTNode,
        node: ASTNode,
        anchor: ASTNode,
    ) {
        val leading = leadingComments(node)
        val target = leadingComments(anchor).firstOrNull() ?: anchor
        val indent = (target.treePrev?.takeIf { it.psi is PsiWhiteSpace }?.text ?: "").substringAfterLast('\n')
        leading.forEach { parent.addChild(it.clone() as ASTNode, target) }
        parent.addChild(node.clone() as ASTNode, target)
        parent.addChild(PsiWhiteSpaceImpl("\n\n$indent"), target)
        val gap = (leading.firstOrNull() ?: node).treePrev?.takeIf { it.psi is PsiWhiteSpace }
        leading.forEach { parent.removeChild(it) }
        parent.removeChild(node)
        gap?.let { parent.removeChild(it) }
    }
}
