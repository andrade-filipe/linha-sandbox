---
does: keeps one report of the last commits
when: on call
reader: the owner, on the phone
asks-owner: never
expires: 2027-01-07
writes: issue
---
```sh
echo "Execução $GITHUB_RUN_ID"
gh api "repos/$GH_REPO/commits?per_page=3" --jq '.[] | "- " + (.commit.message | split("\n")[0])'
```

Summarise what changed.
