---
description: GitHub Actions uses: clauses take a literal owner and do not follow repo transfers or renames
paths:
  - ".github/workflows/*.yml"
  - ".github/workflows/*.yaml"
---

# GitHub Actions `uses:` References

Two GitHub constraints:

- `uses:` cannot contain expressions or variables: `uses: ${{ vars.X }}/repo/...@ref` is rejected.
- `uses:` does not follow repository transfer or rename redirects (API, git and the browser do).
  After a move, every caller fails at parse time: the run shows zero jobs and "workflow was not found".

Rules:

- Reference reusable workflows and actions by their literal current owner and name.
- Don't replace a reusable-workflow call with a `gh workflow run` dispatcher just to gain a variable:
  that loses required-check status, inputs/outputs and `secrets: inherit`.
- When a shared workflow repo moves, sweep its callers: `gh search code 'OLD_OWNER/REPO'` filtered to
  `.github/workflows/`, swap only the owner segment (keep the path and `@ref`), one PR per repo.
