package me.kevinlot.hardening.kotlin

import org.jetbrains.kotlin.KtNodeTypes
import org.jetbrains.kotlin.cli.common.messages.MessageCollector
import org.jetbrains.kotlin.cli.jvm.compiler.EnvironmentConfigFiles
import org.jetbrains.kotlin.cli.jvm.compiler.KotlinCoreEnvironment
import org.jetbrains.kotlin.com.intellij.lang.ASTNode
import org.jetbrains.kotlin.com.intellij.mock.MockProject
import org.jetbrains.kotlin.com.intellij.openapi.util.Disposer
import org.jetbrains.kotlin.com.intellij.openapi.util.UserDataHolderBase
import org.jetbrains.kotlin.com.intellij.pom.PomModel
import org.jetbrains.kotlin.com.intellij.pom.PomModelAspect
import org.jetbrains.kotlin.com.intellij.pom.PomTransaction
import org.jetbrains.kotlin.com.intellij.pom.impl.PomTransactionBase
import org.jetbrains.kotlin.com.intellij.pom.tree.TreeAspect
import org.jetbrains.kotlin.com.intellij.psi.tree.IElementType
import org.jetbrains.kotlin.config.CommonConfigurationKeys
import org.jetbrains.kotlin.config.CompilerConfiguration
import org.jetbrains.kotlin.psi.KtFile
import org.jetbrains.kotlin.psi.KtPsiFactory
import org.jetbrains.kotlin.psi.stubs.elements.KtFileElementType
import sun.reflect.ReflectionFactory

/** The id of a rule, as a `@Suppress` names it. */
@JvmInline
value class RuleName(
    val value: String,
)

/** The project of the Kotlin parser: one for all the files. The rules can change its trees. */
private val PROJECT: MockProject by lazy {
    val configuration = CompilerConfiguration()
    configuration.put(
        CommonConfigurationKeys.MESSAGE_COLLECTOR_KEY,
        MessageCollector.NONE,
    )
    val environment = KotlinCoreEnvironment.createForProduction(
        Disposer.newDisposable(),
        configuration,
        EnvironmentConfigFiles.JVM_CONFIG_FILES,
    )
    val project = environment.project as MockProject
    project.registerService(PomModel::class.java, TreeChanges())
    project
}

/** Reports a finding: the fix runs when the decision allows it. A rule without a fix does not read the decision. */
fun interface Emit {
    @IgnorableReturnValue
    operator fun invoke(
        offset: Int,
        errorMessage: String,
        canBeAutoCorrected: Boolean,
    ): AutocorrectDecision
}

/**
 * A rule whose fix changes the text after the visit: a change of the tree would move the offsets of the next finding.
 */
interface TextRule {
    /** The findings of the last [run]. */
    val findings: List<Finding>

    val ruleName: RuleName

    /** Checks [file], and gives its text: fixed when [fix] is true. */
    @IgnorableReturnValue
    fun run(
        file: KtFile,
        fix: Boolean,
    ): String
}

/** A rule that visits each node of a file, before and after its children. */
abstract class HardeningRule(
    val ruleName: RuleName,
) {
    /** Whether the rule reads the tests too. */
    open val readsTests = true

    /** Visits [node] after its children. */
    open fun after(
        node: ASTNode,
        emit: Emit,
    ) {}

    /** Visits [node] before its children. */
    open fun before(
        node: ASTNode,
        emit: Emit,
    ) {}

    /** Visits [file]: each finding goes to [findings], and the fix runs when [fix] is true. */
    fun run(
        file: KtFile,
        fix: Boolean,
        findings: MutableList<Finding>,
    ) {
        val emit = Emit { offset, message, fixable ->
            val element = file.findElementAt(offset) ?: file
            if (element.isSuppressed(ruleName)) return@Emit AutocorrectDecision.NO_AUTOCORRECT
            findings += Finding(
                fixable = fixable,
                message = message,
                offset = offset,
                rule = ruleName.value,
            )
            if (fix && fixable) AutocorrectDecision.ALLOW_AUTOCORRECT else AutocorrectDecision.NO_AUTOCORRECT
        }
        visit(file.node, emit)
    }

    private fun visit(
        node: ASTNode,
        emit: Emit,
    ) {
        before(node, emit)
        node
            .getChildren(null)
            .forEach { visit(it, emit) }
        after(node, emit)
    }
}

/** The decision of the tool on a finding: the rule changes the code only when it is allowed. */
enum class AutocorrectDecision {
    ALLOW_AUTOCORRECT,
    NO_AUTOCORRECT,
}

/** Runs [fix] when the decision allows it. */
inline fun AutocorrectDecision.ifAutocorrectAllowed(fix: () -> Unit) {
    if (this == AutocorrectDecision.ALLOW_AUTOCORRECT) fix()
}

/** A finding of a rule, at an offset of the text that the rule read. */
data class Finding(
    val fixable: Boolean,
    val message: String,
    val offset: Int,
    val rule: String,
)

/** The element types that the rules read. */
object ElementType {
    val CLASS_BODY: IElementType = KtNodeTypes.CLASS_BODY
    val ENUM_ENTRY: IElementType = KtNodeTypes.ENUM_ENTRY
    val FILE: IElementType = KtFileElementType
    val FUN: IElementType = KtNodeTypes.FUN
    val VALUE_ARGUMENT_LIST: IElementType = KtNodeTypes.VALUE_ARGUMENT_LIST
}

/**
 * The model that lets a rule change a tree: the parser has none. ktlint does the same. The change asks for the
 * TreeAspect, which has no constructor for a project without a model.
 */
private class TreeChanges : UserDataHolderBase(), PomModel {
    @Suppress("UNCHECKED_CAST")
    override fun <T : PomModelAspect?> getModelAspect(aspect: Class<T>): T? {
        if (aspect != TreeAspect::class.java) return null
        val constructor = ReflectionFactory
            .getReflectionFactory()
            .newConstructorForSerialization(
                aspect,
                Any::class.java.getDeclaredConstructor(),
            )
        return constructor.newInstance() as T
    }

    override fun runTransaction(transaction: PomTransaction) {
        (transaction as PomTransactionBase).run()
    }
}

/** The tree of [code]. The name gives the kind: a `.kts` file is a script. */
fun parse(
    name: String,
    code: String,
): KtFile {
    return KtPsiFactory(PROJECT, markGenerated = false).createPhysicalFile(name, code)
}
