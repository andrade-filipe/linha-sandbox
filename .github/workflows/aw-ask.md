---
on:
  issues:
    types: [labeled]
    names: [aw-question]
if: vars.AW_ON != 'false'
permissions: { contents: read, issues: read, pull-requests: read }
imports: [shared/stub.md]
engine: { id: stub }
max-ai-credits: 100
safe-outputs:
  threat-detection: false
  add-comment: { max: 1 }
  add-labels: { allowed: [needs-owner] }
  assign-to-user: { allowed: [andrade-filipe] }
---
Ask the owner one question, with two to four options and your recommendation. Then label and assign the issue.

STUB-PLAN: ask
STUB-ARG-ISSUE: ${{ github.event.issue.number }}
