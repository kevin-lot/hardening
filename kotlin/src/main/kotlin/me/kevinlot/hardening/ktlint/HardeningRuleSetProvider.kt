package me.kevinlot.hardening.ktlint

import com.pinterest.ktlint.cli.ruleset.core.api.RuleSetProviderV3
import com.pinterest.ktlint.rule.engine.core.api.Rule
import com.pinterest.ktlint.rule.engine.core.api.RuleProvider
import com.pinterest.ktlint.rule.engine.core.api.RuleSetId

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
            RuleProvider { ExpressionBodyRule() },
            RuleProvider { NoElseRule() },
            RuleProvider { SortedArgumentsRule() },
            RuleProvider { StandardArgumentListWrappingRule() },
            RuleProvider { StandardChainWrappingRule() },
            RuleProvider { StandardIndentRule() },
            RuleProvider { StandardStringTemplateIndentRule() },
            RuleProvider { WhenEntryRule() },
        )
    }
}
