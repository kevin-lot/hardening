---
# Sorts the docs of a project: short, by subject, and true. The workflow control-tower.yml starts it.
# Compile with `gh aw compile align-design-and-doc`.
concurrency:
  group: align-design-and-doc-${{ inputs.project }}
  job-discriminator: ${{ inputs.project }}
engine:
  id: claude
  model: claude-sonnet-5-5
imports:
  - uses: shared/project-agent.md
    with:
      branch: hardening/align-design-and-doc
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
run-name: "Align the design and the docs: ${{ inputs.project }}"
safe-outputs:
  create-pull-request:
    draft: false
    fallback-as-issue: false
    if-no-changes: ignore
    preserve-branch-name: true
    # These two files are docs too. The other protected files (.github/, .claude/, the build files)
    # stay blocked.
    protected-files:
      exclude:
        - CLAUDE.md
        - README.md
      policy: blocked
    # The branch of a closed pull request is made again from main.
    recreate-ref: true
    # With an open pull request, its branch must stay: this output then writes nothing on GitHub.
    staged: ${{ inputs.pull-request != '' }}
    # gh aw gives no owner to its safe-outputs container: an owner expression breaks the patch.
    target-repo: kevin-lot/${{ inputs.project }}
    title-prefix: "docs: "
  push-to-pull-request-branch:
    fallback-as-pull-request: false
    if-no-changes: ignore
    protected-files:
      exclude:
        - CLAUDE.md
        - README.md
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
      mise --cd hardening run local:hardening:prompt align-design-and-doc
      --save-prompt "${GITHUB_WORKSPACE}/prompt.md"
timeout-minutes: 120
tools:
  # Claude Code's syntax; gh-aw adds the git commands that a pull request needs.
  bash:
    - "cd project"
    # The old numbers of the decisions, and the text of the deleted files.
    - "git diff:*"
    - "git log:*"
    - "git mv:*"
    - "git show:*"
---

# Align the design and the docs

Read the whole file `prompt.md`, next to `project/`, and follow it. You have no other task.

- You can change `README.md` and `CLAUDE.md`: they are docs.
- `git log --diff-filter=D --format= --name-only --no-renames -- design` gives the deleted docs. `git show
  origin/main:<file>` gives the text of a file before your change.
- gh aw refuses the whole pull request when it changes one of these files: a file in a root folder
  that starts with a dot (`.github/`, `.claude/`), a build file or a lock file of the dependencies,
  `AGENTS.md`, `CODE_OF_CONDUCT.md`, `CONTRIBUTING.md`, `DESIGN.md` or `SECURITY.md`. When one needs a
  correction, also of a link, tell it in the pull request.
- Do one or two subjects, then make the pull request and stop, also when work stays: you have 80 turns,
  and each tool call is one turn. A subject is a group of decisions or of features, or the split of
  one file. Tell in the pull request the subjects that stay: the next run does them.
- Make one commit for each subject, in the Conventional Commits format.
- Title of the pull request: "align the design and the docs".
