---
on:
  issues:
    types: [labeled]
    names: [aw-ready]
if: vars.AW_ON != 'false'
permissions: { contents: read, issues: read, pull-requests: read }
imports: [shared/stub.md]
engine: { id: stub }
max-ai-credits: 300
timeout-minutes: 20
checkout: { ref: aw-main }
safe-outputs:
  threat-detection: false
  create-pull-request:
    base-branch: aw-main
    draft: false
    auto-merge: squash
    preserve-branch-name: true
    allowed-branches: ["aw/*"]
    max-patch-size: 50
    protected-files: fallback-to-issue
  dispatch-workflow:
    workflows: [ci, aw-reviewer]
    allowed-refs: ["aw/*"]
    max: 2
---
Solve issue #${{ github.event.issue.number }} with the smallest change that works, and open a pull request.

${{ steps.sanitized.outputs.text }}

STUB-PLAN: author
STUB-ARG-ISSUE: ${{ github.event.issue.number }}
