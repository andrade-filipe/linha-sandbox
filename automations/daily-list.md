---
does: lists the open issues of the day
when: every day
reader: the owner, on the phone
asks-owner: never
expires: 2027-01-07
writes: summary
---
```sh
gh issue list --state open --limit 5 --json number,title --jq '.[] | "#\(.number) \(.title)"'
```
