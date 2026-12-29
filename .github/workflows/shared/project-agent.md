---
# What the agents of the control tower share (decision 0006). The agent works in `project/`, next
# to `hardening/`: mise reads the files of the parent folders, so one must not hold the other.
# The agent can only read GitHub, because it runs the code of the project: a separate job opens the
# pull request, with a token for this project only.
checkout:
  - fetch-depth: 1
    path: hardening
    repository: ${{ github.repository }}
  - current: true
    fetch-depth: 0
    path: project
    # gh aw gives no owner to its safe-outputs container: an owner expression breaks the patch.
    repository: kevin-lot/${{ inputs.project }}
env:
  # A long command stays in the foreground: the agent waits for its result.
  CLAUDE_CODE_DISABLE_BACKGROUND_TASKS: "1"
  # mise installs the tools from mise.lock: the URLs and the checksums are in it.
  MISE_LOCKED: "1"
  MISE_TRUSTED_CONFIG_PATHS: ${{ github.workspace }}
  # mise reads the versions from the GitHub API: the firewall blocks the cache of mise
  # (mise-versions.jdx.dev).
  MISE_USE_VERSIONS_HOST: "0"
import-schema:
  branch:
    description: The branch of the pull request
    required: true
    type: string
jobs:
  # A failed check starts the agent again on its pull request, with the errors. start-agents stops
  # after 1 correction, and this job is then red. gh aw gives no output to the job of the agent: the
  # artifact check-errors tells that the check failed.
  correct:
    env:
      BRANCH: ${{ github.aw.import-inputs.branch }}
      CORRECTION: ${{ inputs.correction }}
      GH_TOKEN: ${{ github.token }}
      # mise run would install all the tools of Hardening: the task needs only yq.
      MISE_TASK_RUN_AUTO_INSTALL: "false"
      PROJECT: ${{ inputs.project }}
    if: ${{ needs.safe_outputs.result == 'success' }}
    needs: [agent, detection, safe_outputs]
    permissions:
      # gh starts the workflow again.
      actions: write
      contents: read
    runs-on: ubuntu-latest
    steps:
      - id: check
        name: Look for the errors of the check
        run: |
          errors="$(gh api "repos/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID}/artifacts" \
            --jq '[.artifacts[] | select(.name == "check-errors")] | length')"
          echo "errors=${errors}" >>"${GITHUB_OUTPUT}"
      - if: ${{ steps.check.outputs.errors != '0' }}
        uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          persist-credentials: false
      - if: ${{ steps.check.outputs.errors != '0' }}
        uses: jdx/mise-action@7e2b3c3d1450331892809a84e22e30e3f52c1e92 # v5.5.0
        with:
          install_args: yq
      - env:
          HARDENING_REPOS: ${{ vars.HARDENING_REPOS }}
        if: ${{ steps.check.outputs.errors != '0' }}
        name: Write the list of the projects
        run: printf '%s\n' "${HARDENING_REPOS}" >mise.local.toml
      - if: ${{ steps.check.outputs.errors != '0' }}
        name: Start the agent again
        run: |
          mise run local:start-agents --repo "${PROJECT}" --workflow "${BRANCH#hardening/}" \
            --correction "$((CORRECTION + 1))" --failed-run "${GITHUB_RUN_ID}"
    timeout-minutes: 10
network:
  allowed:
    # The releases of the mise tools (mise latest).
    - api.github.com
    # The OSV advisories (mise run generated:hardening:audit).
    - api.osv.dev
    # cache-redirector.jetbrains.com redirects there.
    - artifacts-caching-proxy.aws.intellij.net
    # The IntelliJ IDEA of an IntelliJ plugin, its test framework and its modules, and the list of
    # its releases. The other hosts of JetBrains are in `kotlin`.
    - cache-redirector.jetbrains.com
    # The IntelliJ repository (www.jetbrains.com) redirects there. The exact names: anyone can have
    # a host on cloudfront.net.
    - d2cico3c979uwg.cloudfront.net
    - d2s4y8xcwt8bet.cloudfront.net
    # The Dart packages (pub.dev), and the files of the Flutter SDK that its first command gets.
    - dart
    - data.services.jetbrains.com
    - defaults
    - download-cdn.jetbrains.com
    # The downloads of the mise tools, and of Gradle: services.gradle.org redirects to a release.
    - github
    # Gradle, its plugins and Maven Central.
    - java
    - kotlin
    # The list of the Java versions (mise latest java).
    - mise-java.jdx.dev
    - plugins.jetbrains.com
    - rust
    - www.jetbrains.com
# After the agent: the check costs no token, and its result does not stop the pull request. Not with
# `mise run`: the check of the project would get the tools and the settings of Hardening.
post-steps:
  - continue-on-error: true
    env:
      BRANCH: ${{ github.aw.import-inputs.branch }}
      CORRECTION: ${{ inputs.correction }}
      PULL_REQUEST: ${{ inputs.pull-request }}
    id: check
    if: ${{ !cancelled() }}
    name: Check the project
    run: >-
      hardening/mise-tasks/local/check-agent-work --branch "${BRANCH}" --correction "${CORRECTION}"
      --path "${GITHUB_WORKSPACE}/project" --pull-request "${PULL_REQUEST}"
      --save-errors "${RUNNER_TEMP}/check-errors.txt"
    timeout-minutes: 60
  - if: ${{ !cancelled() && steps.check.outcome == 'failure' }}
    uses: actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9 # v7.0.2
    with:
      name: check-errors
      path: ${{ runner.temp }}/check-errors.txt
safe-outputs:
  # No report in an issue: the token is for the project, not for Hardening. A failed run is red.
  github-app:
    client-id: ${{ vars.CONTROL_TOWER_CLIENT_ID }}
    owner: ${{ github.repository_owner }}
    private-key: ${{ secrets.CONTROL_TOWER_PRIVATE_KEY }}
    repositories: ["${{ inputs.project }}"]
  missing-data:
    create-issue: false
  missing-tool:
    create-issue: false
  noop:
    report-as-issue: false
  report-failure-as-issue: false
  report-incomplete:
    create-issue: false
sandbox:
  agent:
    # Gradle, and jbang for the Kotlin tool of Hardening, write their caches there: the home of the
    # sandbox is read-only.
    mounts:
      - /home/runner/.gradle:/home/runner/.gradle:rw
      - /home/runner/.jbang:/home/runner/.jbang:rw
      - /home/runner/.m2:/home/runner/.m2:rw
steps:
  # The sandbox gives LD_LIBRARY_PATH to Java. With it, java starts itself again with its whole
  # classpath as one argument, which is too long for the tests of an IntelliJ plugin.
  - name: Remove the library path of the sandbox
    run: printf '[env]\nLD_LIBRARY_PATH = false\n' >mise.toml
  # A bind mount needs its folder: Docker creates a missing one for root only.
  - name: Cache folders
    run: mkdir --parents /home/runner/.gradle /home/runner/.jbang /home/runner/.m2
  # Only mise, for the task that chooses the branch.
  - uses: jdx/mise-action@7e2b3c3d1450331892809a84e22e30e3f52c1e92 # v5.5.0
    with:
      cache: false
      env: false
      export_path: false
      install: false
      working_directory: hardening
  - env:
      HARDENING_REPOS: ${{ vars.HARDENING_REPOS }}
    name: Write the list of the projects
    run: printf '%s\n' "${HARDENING_REPOS}" >hardening/mise.local.toml
  - env:
      BRANCH: ${{ github.aw.import-inputs.branch }}
      GH_TOKEN: ${{ github.token }}
      # mise run would install all the tools of Hardening: the task needs only yq.
      MISE_TASK_RUN_AUTO_INSTALL: "false"
      PROJECT: ${{ inputs.project }}
      PULL_REQUEST: ${{ inputs.pull-request }}
    name: Choose the branch
    run: |
      git config --global user.email "41898282+github-actions[bot]@users.noreply.github.com"
      git config --global user.name "github-actions[bot]"
      mise --cd hardening install yq
      mise --cd hardening run local:choose-agent-branch --branch "${BRANCH}" \
        --path "${GITHUB_WORKSPACE}/project" --pull-request "${PULL_REQUEST}" --repo "${PROJECT}"
  # The action exports the tools of its folder: the agent gets those of the project, in the versions
  # of the branch.
  - uses: jdx/mise-action@7e2b3c3d1450331892809a84e22e30e3f52c1e92 # v5.5.0
    with:
      working_directory: project
  # The libraries that the check of the project builds, as in the CI of the project.
  - env:
      MISE_TASK_RUN_AUTO_INSTALL: "false"
      PROJECT: ${{ inputs.project }}
    name: System packages
    run: |
      mise --cd hardening run local:install-system-packages --repo "${PROJECT}"
  - env:
      FAILED_RUN: ${{ inputs.failed-run }}
      GH_TOKEN: ${{ github.token }}
    if: ${{ inputs.failed-run != '' }}
    name: Errors of the last check
    run: gh run download "${FAILED_RUN}" --name check-errors --repo "${GITHUB_REPOSITORY}"
tools:
  edit:
  # The agent reads the files of the checkout only.
  github: false
  # The time limit of a command, in seconds. The default is 60: too short for a build.
  timeout: 1800
---

# The place of the work

- The project is in `project/`. Start with `cd project`, then stay there. Read its `CLAUDE.md`.
- The branch `${{ github.aw.import-inputs.branch }}` exists, and git is on it. Do not make another
  branch.
- Run each command alone, exactly as written: no `;`, `&&`, `|`, loop or redirection. Bash refuses
  each command that is not in the list of this workflow. If Bash refuses a command, run its parts
  one at a time.
- No user can answer you. When you have a doubt, leave the code as it is, and tell it in the pull
  request.
- Do not run `mise run local:check`, also when `prompt.md` asks for it. The workflow runs it after you,
  and starts you again when it fails. Compile the code that you change with a short command that the
  workflow allows: `cargo check`, `flutter analyze`, `./gradlew compileKotlin compileTestKotlin`.
- When the file `check-errors.txt` is next to `project/`, this check failed on the open pull request.
  Read it, correct only these errors, push, and stop. When you cannot correct an error, undo the change
  that causes it, and tell it in the message of the commit. Do nothing else of `prompt.md`.
- Format each file that you change: `dart format <file>`, or for Kotlin the automatic fixes of Hardening
  when the workflow has them. For Rust, the rules of the project are in
  `.claude/rules/apply-guidelines-generated/`:
  - With `rust-layout.md` and `one-import.md`: `cargo fmt --all -- --config imports_granularity=Item`.
  - With `rust-layout.md` only: `cargo fmt --all`.
  - Without `rust-layout.md`: do not run `cargo fmt`.
- The check of the project does not look at the format: only Hardening does.
- Do not change `.github/`: the pull request would be refused. Tell in its text what it needs.
- The open pull request of this branch: "${{ inputs.pull-request }}".
  - With no number, the branch starts from `main`. When the work is done, make a pull request if the
    branch has a commit that `origin/main` does not have.
  - With a number, the branch has the commits of this pull request, and `main` is merged in it. A
    person can have added commits: keep them, and do not undo their choices. When the work is done,
    push to this pull request if the branch has a commit that `origin/${{ github.aw.import-inputs.branch }}`
    does not have. Do not make another pull request.
  - Else, stop: propose nothing.
