---
on:
  schedule:
    - cron: "*/15 * * * *"
  workflow_dispatch:
if: vars.AW_ON != 'false'
permissions: { contents: read, issues: read, pull-requests: read }
imports: [shared/stub.md]
engine: { id: stub }
max-ai-credits: 100
steps:
  - name: Find the report that is already open
    env: { GH_TOKEN: "${{ github.token }}" }
    run: mkdir -p /tmp/gh-aw/agent && echo "$(gh issue list --repo "$GITHUB_REPOSITORY" --label aw-report --state open --json number --jq '.[0].number // "none"')" > /tmp/gh-aw/agent/report-issue.txt
safe-outputs:
  threat-detection: false
  create-issue: { title-prefix: "[aw] ", labels: [aw-report] }
  update-issue: { body: , target: "*", required-labels: [aw-report], operation: replace-island }
---
Report the state of the repository. `/tmp/gh-aw/agent/report-issue.txt` has the number of the report
that is already open: update it. If it says `none`, open one.

STUB-PLAN: report
