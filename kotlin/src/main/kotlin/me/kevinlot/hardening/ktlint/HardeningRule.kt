package me.kevinlot.hardening.ktlint

import com.pinterest.ktlint.rule.engine.core.api.AutocorrectDecision
import com.pinterest.ktlint.rule.engine.core.api.ElementType
import com.pinterest.ktlint.rule.engine.core.api.Rule
import com.pinterest.ktlint.rule.engine.core.api.RuleAutocorrectApproveHandler
import com.pinterest.ktlint.rule.engine.core.api.RuleId
import com.pinterest.ktlint.rule.engine.core.api.editorconfig.EditorConfigProperty
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.psi.KtFile

/** The function that reports a finding to ktlint. */
typealias Emit = (offset: Int, errorMessage: String, canBeAutoCorrected: Boolean) -> AutocorrectDecision

/** A rule of the rule set hardening: it does not visit a generated file. */
abstract class HardeningRule(
    id: String,
    usesEditorConfigProperties: Set<EditorConfigProperty<*>> = emptySet(),
    visitorModifiers: Set<VisitorModifier> = emptySet(),
) : Rule(
        about = HARDENING,
        ruleId = RuleId(id),
        usesEditorConfigProperties = usesEditorConfigProperties,
        visitorModifiers = visitorModifiers,
    ),
    RuleAutocorrectApproveHandler {
    // ktlint makes a new rule for each file, so the value is for one file.
    private var generated = false

    /** Visits [node] after its children. */
    open fun after(
        node: ASTNode,
        emit: Emit,
    ) {}

    final override fun afterVisitChildNodes(
        node: ASTNode,
        emit: Emit,
    ) {
        if (generated) return
        after(node, emit)
    }

    /** Visits [node] before its children. */
    open fun before(
        node: ASTNode,
        emit: Emit,
    ) {}

    final override fun beforeVisitChildNodes(
        node: ASTNode,
        emit: Emit,
    ) {
        if (node.elementType == ElementType.FILE) generated = isGenerated(node)
        if (generated) return
        before(node, emit)
    }

    private fun isGenerated(file: ASTNode): Boolean {
        val path = (file.psi as? KtFile)?.virtualFilePath.orEmpty()
        return isGenerated(content = file.text, path = path)
    }
}
