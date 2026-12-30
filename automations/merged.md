---
does: notes what just merged
when: after merge
reader: the owner
asks-owner: never
expires: 2027-01-07
writes: summary
---
```sh
gh pr view "$NUMBER" --json number,title,state --jq '"Merged: #\(.number) \(.title) (\(.state))"'
```
