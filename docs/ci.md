# Hardening in the CI

Hardening is private. A deploy key of Hardening, a secret of the project,
can read Hardening only. The CI gets the project, then the commit of the
submodule with this key:

```yaml
- uses: actions/checkout@<sha> # v7
  with:
    persist-credentials: false
- name: Find the commit of Hardening
  id: hardening
  run: echo "sha=$(git rev-parse HEAD:tools/hardening)" >> "${GITHUB_OUTPUT}"
- uses: actions/checkout@<sha> # v7
  with:
    path: tools/hardening
    persist-credentials: false
    ref: ${{ steps.hardening.outputs.sha }}
    repository: kevin-lot/hardening
    ssh-key: ${{ secrets.HARDENING_DEPLOY_KEY }}
```
