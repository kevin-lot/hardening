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
    # The Dart packages (pub.dev), and the files of the Flutter SDK that its first command gets.
    - dart
    - defaults
    # The downloads of the mise tools.
    - github
    # The list of the Java versions (mise latest java).
    - mise-java.jdx.dev
    - rust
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
steps:
  # The action exports the tools of its folder: the agent gets those of the project.
  - uses: jdx/mise-action@7e2b3c3d1450331892809a84e22e30e3f52c1e92 # v5.5.0
    with:
      working_directory: project
  # The libraries that the check of the project builds, as in the CI of the project.
  - env:
      # mise run would install all the tools of Hardening: the task needs only yq.
      MISE_TASK_RUN_AUTO_INSTALL: "false"
      PROJECT: ${{ inputs.project }}
    name: System packages
    run: |
      mise --cd hardening install yq
      mise --cd hardening run local:install-system-packages --repo "${PROJECT}"
  - env:
      BRANCH: ${{ github.aw.import-inputs.branch }}
    name: Make the branch
    run: |
      git -C project switch --create "${BRANCH}"
      git config --global user.email "41898282+github-actions[bot]@users.noreply.github.com"
      git config --global user.name "github-actions[bot]"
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
- Format each file that you change, with `cargo fmt` or `dart format <file>`: the check refuses a
  file that is not formatted.
- Do not change `.github/` or `CLAUDE.md`: the pull request would be refused. Tell in its text what
  they need.
- When the work is done, make a pull request from this branch if it has a commit that `origin/main`
  does not have. Else, stop: propose nothing.
