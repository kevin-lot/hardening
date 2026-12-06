package me.kevinlot.hardening.ktlint

import com.pinterest.ktlint.cli.ruleset.core.api.RuleSetProviderV3
import com.pinterest.ktlint.rule.engine.core.api.Rule
import com.pinterest.ktlint.rule.engine.core.api.RuleProvider
import com.pinterest.ktlint.rule.engine.core.api.RuleSetId
import me.kevinlot.hardening.ktlint.layout.ArgumentListRule
import me.kevinlot.hardening.ktlint.layout.BinaryExpressionRule
import me.kevinlot.hardening.ktlint.layout.ChainWrappingRule
import me.kevinlot.hardening.ktlint.layout.ExpressionBodyRule
import me.kevinlot.hardening.ktlint.layout.StandardArgumentListWrappingRule
import me.kevinlot.hardening.ktlint.layout.StandardChainWrappingRule
import me.kevinlot.hardening.ktlint.layout.StandardIndentRule
import me.kevinlot.hardening.ktlint.layout.StandardStringTemplateIndentRule
import me.kevinlot.hardening.ktlint.layout.WhenEntryRule
import me.kevinlot.hardening.ktlint.rules.DeclarationOrderRule
import me.kevinlot.hardening.ktlint.rules.NoElseRule
import me.kevinlot.hardening.ktlint.rules.NoInfixDeclarationRule
import me.kevinlot.hardening.ktlint.rules.ShortCommentsRule
import me.kevinlot.hardening.ktlint.rules.SortedArgumentsRule
import me.kevinlot.hardening.ktlint.rules.SortedFunctionsRule

/** The maintainer of the Hardening rules. */
internal val HARDENING =
    Rule.About(issueTrackerUrl = "", maintainer = "Hardening", repositoryUrl = "https://github.com/kevin-lot/hardening")

/** The rule set `hardening`: ktlint finds it through META-INF/services, and orders the rules itself. */
class HardeningRuleSetProvider : RuleSetProviderV3(RuleSetId("hardening")) {
    override fun getRuleProviders(): Set<RuleProvider> {
        return setOf(
            RuleProvider { ArgumentListRule() },
            RuleProvider { BinaryExpressionRule() },
            RuleProvider { ChainWrappingRule() },
            RuleProvider { DeclarationOrderRule() },
            RuleProvider { ExpressionBodyRule() },
            RuleProvider { NoElseRule() },
            RuleProvider { NoInfixDeclarationRule() },
            RuleProvider { ShortCommentsRule() },
            RuleProvider { SortedArgumentsRule() },
            RuleProvider { SortedFunctionsRule() },
            RuleProvider { StandardArgumentListWrappingRule() },
            RuleProvider { StandardChainWrappingRule() },
            RuleProvider { StandardIndentRule() },
            RuleProvider { StandardStringTemplateIndentRule() },
            RuleProvider { WhenEntryRule() },
        )
    }
}
