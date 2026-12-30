#!/usr/bin/env bash
# What the author reads. Refuses an issue the owner did not ask for, or one that somebody changed after the owner asked.
set -euo pipefail
. "$(dirname "$0")/lib.sh"
at=$(api "issues/$ISSUE/events" --paginate --jq '.[] | select(.event == "labeled" and .label.name == "agent-ready") | [.actor.login, .created_at] | @tsv' | tail -1)
[ "${at%%$'\t'*}" = "$OWNER" ] || { echo "the owner did not put agent-ready on this issue"; exit 1; }
at=${at##*$'\t'}
later=$(
  api "issues/$ISSUE/events" --paginate --jq ".[] | select(.event == \"renamed\" and .actor.login != \"$OWNER\" and .created_at > \"$at\") | .id"
  gh api graphql -F owner='{owner}' -F repo='{repo}' -F n="$ISSUE" -f query='query($owner:String!,$repo:String!,$n:Int!){repository(owner:$owner,name:$repo){issue(number:$n){userContentEdits(last:50){nodes{editedAt editor{login}}}}}}' \
    --jq ".data.repository.issue.userContentEdits.nodes[]? | select(.editor.login != \"$OWNER\" and .editedAt > \"$at\") | .editedAt"
)
[ -z "$later" ] || { echo "somebody changed the issue after the owner asked: label it again"; exit 1; }

pr=$(gh pr list --head "$BRANCH" --state open --json number,isCrossRepository --jq 'first(.[] | select(.isCrossRepository | not) | .number) // empty')
waiting=$(api "issues?state=open&labels=needs-owner&per_page=100" --jq length)
if [ -z "$pr" ] && [ "$waiting" -ge "$MAX_WAITING" ]; then echo "busy=true" >> "$GITHUB_OUTPUT"; echo "sha=$GITHUB_SHA" >> "$GITHUB_OUTPUT"; exit 0; fi # the owner is the bottleneck: no new work

rm -rf .facts && mkdir .facts
by_owner=".[] | select(.user.login == \"$OWNER\") | .body // empty"
{
  api "issues/$ISSUE" --jq 'if .state == "open" and ([.labels[].name] | index("agent-ready")) then "# " + .title + "\n\n" + (.body // "") else error("closed or without the label") end'
  echo; echo "## The owner added"; api "issues/$ISSUE/comments" --paginate --jq "$by_owner"
  if [ -n "$pr" ]; then
    git checkout -q --detach "origin/$BRANCH"
    echo; echo "## Your pull request #$pr did not pass. Fix this"
    api "issues/$pr/comments" --paginate --jq '.[] | select(.user.login == "github-actions[bot]" and (.body | startswith("<!-- line-report -->"))) | .body'
    api "issues/$pr/comments" --paginate --jq "$by_owner"; api "pulls/$pr/reviews" --paginate --jq "$by_owner"
  fi
} > .facts/task.md
echo "sha=$(git rev-parse HEAD)" >> "$GITHUB_OUTPUT"
