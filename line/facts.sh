#!/usr/bin/env bash
# What the reviewer reads, taken from the exact commit under judgement. Fails when there is nothing to judge.
set -euo pipefail
. "$(dirname "$0")/lib.sh"
[ "$AGENTS_ON" = true ] || { echo "agents are switched off"; exit 1; }
[ "$CHECK" = success ] || { echo "check is red: no model is called"; exit 1; }
if approved; then echo "approved=true" >> "$GITHUB_OUTPUT"; exit 0; fi
[ "$ROUND" -le 3 ] || { echo "three rounds are over: only the owner's approval counts now"; exit 1; }
rm -rf .facts && mkdir .facts
api "pulls/$PR" --jq '"# " + .title + "\n\n" + (.body // "")' > .facts/pull-request.md
git diff --no-renames "$BASE...$HEAD" > .facts/change.diff
