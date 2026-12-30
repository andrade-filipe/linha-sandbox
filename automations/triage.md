---
does: says what an issue asks for and what is missing to start on it
when: label:triage
reader: whoever opened the issue
asks-owner: never
expires: 2027-01-07
writes: comment
---
```sh
gh issue view "$NUMBER" --json number,title,body --jq '"Issue #\(.number): \(.title)\n\n\(.body)"'
```

Say in three lines what this issue asks for and what is missing.
