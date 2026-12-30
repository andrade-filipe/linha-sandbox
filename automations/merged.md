---
does: notes what just merged
when: after merge
reader: the owner
asks-owner: never
expires: 2026-12-29
writes: summary
---
```sh
gh pr view "$NUMBER" --json number,title,state --jq '"Merged: #\(.number) \(.title) (\(.state))"'
```
