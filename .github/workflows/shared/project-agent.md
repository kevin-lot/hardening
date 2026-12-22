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
  # A long check stays in the foreground: the agent waits for its result.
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
tools:
  edit:
  # The agent reads the files of the checkout only.
  github: false
  # The time limit of a command, in seconds. The default is 60: too short for the check.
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
- The check is `mise run local:check`. Run it as the CI of the project runs it: with
  `xvfb-run --auto-servernum` before it when the CI has it.
- Format each file that you change: `cargo fmt --all -- --config imports_layout=Vertical`, `dart format
  <file>`, or for Kotlin the automatic fixes of Hardening when the workflow has them. The check of
  the project does not look at the format: only Hardening does.
- Do not change `.github/` or `CLAUDE.md`: the pull request would be refused. Tell in its text what
  they need.
- The open pull request of this branch: "${{ inputs.pull-request }}".
  - With no number, the branch starts from `main`. When the work is done, make a pull request if the
    branch has a commit that `origin/main` does not have.
  - With a number, the branch has the commits of this pull request, and `main` is merged in it. A
    person can have added commits: keep them, and do not undo their choices. When the work is done,
    push to this pull request if the branch has a commit that `origin/${{ github.aw.import-inputs.branch }}`
    does not have. Do not make another pull request.
  - Else, stop: propose nothing.
