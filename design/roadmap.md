# Roadmap

Only what is not started. Remove an item when its work starts. A proposal is not a decision: the user
decides before the code.

## The next subjects

In this order. A rule for all the languages is one general rule, not one rule for each language. Each
one comes with its check in the tool of each language.

### 1. `andThen` in Dart, and the long `?.let` in Kotlin

In Rust, the rule `visible-choice` asks for a `match` in place of a choice in a chain, and for a short closure.
Dart and Kotlin have no rule.

Proposal: the same limit in the three languages. More code goes in a function that has a name.

```dart
// Not good
return json.andThen(
  (json) => switch (json) {
    {'snapshot': final int time} => Ok(Snapshot(time)),
    _ => const Err(UnreadableAnswer()),
  },
);

// Good
return json.andThen(_snapshotOf);
```

To decide: in Dart, `andThen` is a name of the projects, not of the language. `ifOk` tells more.

### 2. A `when` without `else` on an enum or a sealed class

With an `else`, the compiler says nothing when the type gets a new case.

- Kotlin: the tool must know the types. This needs the Analysis API of Kotlin in `tools/kotlin`.
- Rust: make sure that `wildcard_enum_match_arm` of clippy (group `restriction`) reports each case.
- Dart: many `_ =>` are correct, on a type that is not an enum or a sealed class. The rule must read
  the type.

Proposal: forbid the `else`, or the `_`, on these types only.

### 3. `return@label` in Kotlin

Proposal: forbid it.

| Code | In its place |
|---|---|
| `return@forEach` | A `for` loop with `continue`. The tool corrects the simple ones. |
| Another label | A function that has a name, with a `return`. The tool only reports it. |

### 4. The agents propose a rule

When the same finding comes back in the reviews, the agent proposes a new rule.

Proposal: the agent writes an issue only, and the user decides. The agents do not work on Hardening.

### 5. `local:hardening:audit-github` on a schedule

Today the user runs it on their computer.

Proposal: do not do it. These settings change rarely, and the CI would need more rights.

### 6. The rich errors of Kotlin

When KEEP-0462 is stable: `Feed | NotFound` in place of `Outcome<Feed, FeedFailure>`.

## After these subjects

Synchronize the projects with all the new rules, with one pull request for each project.

## Tool rules

Hardening takes the strictest form of a rule. Write a tool rule when a tool can decide it. Leave the
other errors to the agent: the tool index shows `none` for their rule.

Write the rule in the linter that the language already uses. One program that
reads all the languages costs too much.

ast-grep is for simple bans, with a `fix`. Do not use it to sort with exceptions: that needs a plugin.
