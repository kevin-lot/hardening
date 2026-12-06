---
id: github-actions-ci
level: SOFT_STYLE
languages: [repository]
paths: [".github/workflows/*.yml", ".github/workflows/*.yaml"]
check: []
---

# GitHub Actions CI

The checks of a change are in one workflow: `.github/workflows/ci.yml`.

- `check` and `audit` are jobs of `ci.yml`. They are not separate workflows.
- `ci.yml` has this `concurrency` block:

  ```yaml
  # A new commit on a pull request cancels the run of the older one. Each push to main runs to
  # the end.
  concurrency:
    cancel-in-progress: ${{ github.event_name == 'pull_request' }}
    group: ${{ github.workflow }}-${{ github.ref }}
  ```

- The last job is `ci-passed`. It needs all the other jobs and runs with `if: always()`.
  It fails when one of these jobs did not pass:

  ```yaml
  ci-passed:
    if: always()
    needs: [audit, check]
    runs-on: ubuntu-latest
    steps:
      - name: Every job passed
        env:
          RESULTS: ${{ join(needs.*.result, ' ') }}
        run: |
          echo "Results: ${RESULTS}"
          for result in ${RESULTS}; do
            if [[ "${result}" != success ]]; then
              exit 1
            fi
          done
  ```

- The branch protection asks only for `ci-passed`.

A workflow that does not check a change stays apart. For example: the deployment of the pages, a
release, or an agentic workflow.

## Reason

- One workflow gives one place to read the result of a change.
- The `concurrency` block stops the runs of the old commits of a pull request. A push to the main
  branch always runs to the end.
- The branch protection asks for one name. A new job does not change the settings of the
  repository.
- A job that GitHub skips does not block a pull request. `ci-passed` sees a skipped job and fails.

## Fix

An agent fixes the workflows. No tool has an automatic fix.

1. Move the jobs of the other check workflows into `ci.yml`, then remove these workflows.
2. Add the `concurrency` block.
3. Add the job `ci-passed`, with all the other jobs in its `needs`.
4. Tell the user to set `ci-passed` as the only required check of the branch protection.

## Exceptions

The `CLAUDE.md` of the project can change the rule. Write the reason there.

## When in doubt

Ask the user before you remove a workflow. Only a person changes the branch protection.
