---
# Updates the tools and the dependencies of a project. The workflow control-tower.yml starts it.
# Compile with `gh aw compile update-dependencies`.
concurrency:
  group: update-dependencies-${{ inputs.project }}
  job-discriminator: ${{ inputs.project }}
engine:
  # Claude Code's own flag: the schema has no effort key.
  args: ["--effort", "low"]
  id: claude
  model: claude-sonnet-5-5
imports:
  - uses: shared/project-agent.md
    with:
      branch: hardening/update-dependencies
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
        description: The name of the project in the variable HARDENING_REPOS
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
run-name: "Update the dependencies: ${{ inputs.project }}"
safe-outputs:
  create-pull-request:
    draft: false
    fallback-as-issue: false
    if-no-changes: ignore
    preserve-branch-name: true
    # The build files of Cargo, Gradle and pub are the subject of the pull request. The other
    # protected files (.github/, CLAUDE.md) stay blocked.
    protected-files:
      exclude:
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
    title-prefix: "build(deps): "
  push-to-pull-request-branch:
    fallback-as-pull-request: false
    if-no-changes: ignore
    protected-files:
      exclude:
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
      # mise run would install all the tools of Hardening: the prompt needs none.
      MISE_TASK_RUN_AUTO_INSTALL: "false"
    name: Write the prompt in one file
    run: >-
      mise --cd hardening run local:hardening:prompt update-dependencies
      --save-prompt "${GITHUB_WORKSPACE}/prompt.md"
timeout-minutes: 120
tools:
  # Claude Code's syntax; gh-aw adds the git commands that a pull request needs.
  bash:
    # The versions of Gradle, of its plugins, of Maven Central and of IntelliJ IDEA. A `*` next to
    # the prefix takes the rest of the URL: `:*` needs a space after the prefix.
    # The URL of the JetBrains releases has `&`: the shell needs it in quotes.
    - 'curl --fail --location --show-error --silent "https://data.services.jetbrains.com/products/releases?code=IIU&latest=true&type=release"'
    - "curl --fail --location --show-error --silent https://plugins.gradle.org/m2/*"
    - "curl --fail --location --show-error --silent https://repo.maven.apache.org/maven2/*"
    - "curl --fail --location --show-error --silent https://services.gradle.org/*"
    - "./gradlew:*"
    - "cargo check:*"
    - "cargo fmt:*"
    - "cargo update:*"
    - "cd project"
    - "dart format:*"
    # The code that a Dart package generates, after its update.
    - "dart run build_runner:*"
    - "flutter analyze:*"
    - "flutter pub:*"
    - "mise install"
    - "mise latest:*"
    - "mise lock --platform linux-x64:*"
    - "mise run generated:hardening:audit"
    # The RustSec advisories of a project that has this task.
    - "mise run local:audit"
---

# Update the dependencies

Read the whole file `prompt.md`, next to `project/`, and follow it.

- Do not change `CLAUDE.md`: the pull request would be refused. Tell in its text what it needs.

Title of the pull request: "update the dependencies".
