---
does: says, on wednesdays, which pull requests are open
when: wednesday
reader: the owner, on the phone
asks-owner: never
expires: 2026-12-29
writes: summary
---
```sh
gh pr list --state open --limit 5 --json number,title --jq '.[] | "#\(.number) \(.title)"'
```

Say which of these deserve a look today.
