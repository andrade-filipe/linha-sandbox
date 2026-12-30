---
does: turns a question into a task for the author
when: label:question
reader: the author agent
asks-owner: never
expires: 2027-01-07
writes: issue
label: agent-ready
---
```sh
gh issue view "$NUMBER" --json number,title,body --jq '"Issue #\(.number): \(.title)\n\n\(.body)"'
```

Say what the author should do. Stay silent when there is nothing to do.
