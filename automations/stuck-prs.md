---
does: every Monday, says which pull requests are stuck and what to do about each
when: monday
reader: the owner, on the phone
asks-owner: never
expires: 2027-01-07
writes: issue
---
```sh
gh pr list --state open --json number,title,updatedAt,isDraft \
  --jq '.[] | select(.isDraft | not) | select(.updatedAt < (now - 3*86400 | todate)) | "#\(.number) \(.title), quiet since \(.updatedAt)"'
```

Say which of these deserve an action today, and which action, most important first.
