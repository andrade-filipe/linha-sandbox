---
does: says how much work an issue is and whether something in the repository already solves it
when: label:worth-it
reader: the owner, on the phone
asks-owner: the issue would change a path listed in the CODEOWNERS file
expires: 2027-06-30
writes: comment
---
```sh
[ -n "$NUMBER" ] || exit 0
issue=$(gh api "repos/{owner}/{repo}/issues/$NUMBER" --jq 'select(.state == "open") | "#\(.number) \(.title)\n\n\(.body // "")"')
[ -n "$issue" ] || exit 0
echo "## The issue"; echo "$issue"
echo; echo "## CODEOWNERS: paths only the owner changes"; cat .github/CODEOWNERS
echo; echo "## README"; sed -n '1,40p' README.md
echo; echo "## Files"; git ls-files | sed -n '1,200p'
echo; echo "## Definitions in src and tests"; { grep -rnE '^(def|class) |^"""' src tests || true; } | sed -n '1,200p'
echo; echo "## Code (notes left out)"; git ls-files src check.sh | grep -v '/note_' | while read -r f; do echo "### $f"; sed -n '1,120p' "$f"; done
```

Say how much work it is (small, medium or large, with one line of why), and name the file and function that already solve it, or say that nothing does. Judge only by the facts and say what you could not see. Never stay silent about an open issue.
