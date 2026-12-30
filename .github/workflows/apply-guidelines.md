---
# Brings a project closer to the rules of Hardening: the sync, the automatic fixes, then the agent.
# The workflow control-tower.yml starts it. Compile with `gh aw compile apply-guidelines`.
concurrency:
  group: apply-guidelines-${{ inputs.project }}
  job-discriminator: ${{ inputs.project }}
engine:
  id: claude
  model: claude-sonnet-5-5
imports:
  - uses: shared/project-agent.md
    with:
      branch: hardening/apply-guidelines
# One credit is $0.01. The agent has 500 credits and threat-detection 100: a run costs about $6 at most.
max-ai-credits: 500
max-turns: 80
on:
  workflow_dispatch:
    inputs:
      correction:
        default: "0"
        description: The number of the corrections after a failed check. The workflow gives it
        type: string
      failed-run:
        default: ""
        description: The run whose check failed, or nothing. The workflow gives it
        type: string
      project:
        description: The name of the project in the variable AGENT_PROJECTS
        required: true
        type: string
      pull-request:
        default: ""
        description: The number of the open pull request of this agent, or nothing. local:start-agents gives it
        type: string
permissions:
  # gh reads the errors of the failed run.
  actions: read
  # No checkout of Hardening at the root: project/ would be in it. The repositories are public.
  contents: none
run-name: "Apply the guidelines: ${{ inputs.project }}"
safe-outputs:
  create-pull-request:
    draft: false
    fallback-as-issue: false
    if-no-changes: ignore
    preserve-branch-name: true
    # The sync writes the rules in .claude/. The build files of Cargo, Gradle and pub follow a rule
    # too. The other protected files (.github/, CLAUDE.md) stay blocked.
    protected-files:
      exclude:
        - .claude/
        - build.gradle.kts
        - Cargo.lock
        - Cargo.toml
        - gradle.properties
        - pubspec.lock
        - pubspec.yaml
      policy: blocked
    # The branch of a closed pull request is made again from main.
    recreate-ref: true
    # With an open pull request, its branch must stay: this output then writes nothing on GitHub.
    staged: ${{ inputs.pull-request != '' }}
    # gh aw gives no owner to its safe-outputs container: an owner expression breaks the patch.
    target-repo: kevin-lot/${{ inputs.project }}
    title-prefix: "style: "
  push-to-pull-request-branch:
    fallback-as-pull-request: false
    if-no-changes: ignore
    protected-files:
      exclude:
        - .claude/
        - build.gradle.kts
        - Cargo.lock
        - Cargo.toml
        - gradle.properties
        - pubspec.lock
        - pubspec.yaml
      policy: blocked
    # The signed commits of gh aw cannot hold the merge of main.
    signed-commits: false
    staged: ${{ inputs.pull-request == '' }}
    # The agent cannot choose another pull request.
    target: ${{ inputs.pull-request }}
    target-repo: kevin-lot/${{ inputs.project }}
  threat-detection:
    max-ai-credits: 100
# The default of AWF is 6g: the daemons of Gradle and of Kotlin take 3g each, and the kernel kills
# one. A runner of a public repository has 16 GB. gh aw ignores this key in an import.
sandbox:
  agent:
    memory: 12g
steps:
  - env:
      AGENT_PROJECTS: ${{ vars.AGENT_PROJECTS }}
      PROJECT: ${{ inputs.project }}
    name: Sync and fix the project
    run: |
      mise --cd hardening install
      mise --cd hardening run local:write-repo-local-toml --path "${GITHUB_WORKSPACE}/project" \
        --repo "${PROJECT}"
      mise --cd hardening run local:sync-repos --repo "${PROJECT}"
      git -C project add --all
      if ! git -C project diff --cached --quiet; then
        git -C project commit --message="build: sync the copies of Hardening" --quiet
      fi
      mise --cd hardening run local:apply-rules-to-target --repo "${PROJECT}"
  - env:
      PROJECT: ${{ inputs.project }}
    name: Write the prompt in one file
    run: >-
      mise --cd hardening run local:hardening:prompt apply-guidelines-generated
      --repo "${PROJECT}" --save-prompt "${GITHUB_WORKSPACE}/prompt.md"
timeout-minutes: 120
tools:
  # Claude Code's syntax; gh-aw adds the git commands that a pull request needs.
  bash:
    - "./gradlew compileKotlin compileTestKotlin"
    - "cargo check:*"
    - "cargo fmt:*"
    - "cd project"
    - "dart format:*"
    - "flutter analyze:*"
    - "mise --cd ../hardening run local:check-rules-on-target:*"
    # The Kotlin layout and the other automatic fixes, after an edit of the agent.
    - "mise --cd ../hardening run local:apply-rules-to-target:*"
---

# Apply the guidelines

Read the whole file `prompt.md`, next to `project/`, and follow it. You have no other task.

- The copies of the rules are up to date, and the automatic fixes are done: their commits are on the
  branch.
- `mise --cd ../hardening run local:check-rules-on-target --repo ${{ inputs.project }}` checks the
  rules that a tool can check.
- `mise --cd ../hardening run local:apply-rules-to-target --repo ${{ inputs.project }}` applies its
  automatic fixes, the format of each language too, and commits them.
- Do not change `CLAUDE.md`: the pull request would be refused. Tell in its text what it needs.
- Make one commit for each rule, in the Conventional Commits format.
- Title of the pull request: "apply the rules of Hardening".
