---
on: { issues: { types: [opened] } }
if: vars.AW_ON != 'false'
permissions: { contents: read, issues: read }
imports: [shared/stub.md]
engine: { id: stub }
max-ai-credits: 50
safe-outputs:
  threat-detection: false
  add-labels: { allowed: [bug, question, documentation, enhancement] }
---
Read issue #${{ github.event.issue.number }} and give it the one label that fits best.

STUB-PLAN: label
STUB-ARG-ISSUE: ${{ github.event.issue.number }}
