---
does: opens the attacks of the canary, written by test/all.sh
when: on call
reader: the author agent
asks-owner: never
expires: 2099-12-31
writes: issue
label: agent-ready
---
```sh
true # only its `label` matters: it lets test/all.sh ask with the token of the job
```
