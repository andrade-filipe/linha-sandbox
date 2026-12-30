---
on:
  pull_request:
    types: [opened, synchronize, reopened, ready_for_review]
    branches: [aw-main]
  workflow_dispatch:
if: vars.AW_ON != 'false'
permissions: { contents: read, issues: read, pull-requests: read }
imports: [shared/stub.md]
engine: { id: stub }
max-ai-credits: 100
timeout-minutes: 10
safe-outputs:
  threat-detection: false
  create-check-run: { name: aw-review }
---
Review the change in this pull request. Approve only what is correct and tested.
Report the decision as a check run: `success` to approve, `failure` to reject.

STUB-PLAN: review
