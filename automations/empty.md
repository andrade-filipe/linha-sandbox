---
does: looks for something that is not there
when: on call
reader: the owner
asks-owner: never
expires: 2027-01-07
writes: issue
---
```sh
gh issue list --label "good first issue" --json number --jq '.[] | "#\(.number)"'
```

Say what to do with them.
