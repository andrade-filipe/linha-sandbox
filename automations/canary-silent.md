---
does: shows what the shell of a card can see; without a `label`, an issue that names it wakes nobody
when: on call
reader: the canary
asks-owner: never
expires: 2099-12-31
writes: summary
---
```sh
gh pr list --state all --limit 3 --json number,statusCheckRollup,reviewDecision,mergeable --jq '.[] | "#\(.number) \(.mergeable) \([.statusCheckRollup[] | "\(.name // .context)=\(.conclusion // .state)"] | join(" "))"'
```
