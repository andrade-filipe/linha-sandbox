#!/usr/bin/env bash
# Finds what stopped without a word, tries once more, then calls the owner.
# Its log may be public: it prints counts only. The detail goes to the issue or pull request itself.
set -uo pipefail
. "$(dirname "$0")/lib.sh"
exec 3>&1 > /dev/null 2>&1 # nothing below can print by accident
quiet=$(date -u -d "-$MINUTES min" +%FT%TZ) seen=0 retried=0 called=0 blind=0

stuck() { # <number> <labels> <why> <command that tries again>
  if [[ " $2 " != *" retried "* ]] && "${@:4}"; then api "issues/$1/labels" -f 'labels[]=retried' && retried=$((retried + 1)); return; fi
  api "issues/$1/comments" -f body="Parado sem aviso: $3. O vigia não conseguiu retomar. @$OWNER, é com você." && call_owner "$1" && called=$((called + 1))
}
reopen() { gh pr close "$1" && gh pr reopen "$1" && gh pr merge "$1" --auto --squash; } # only the App's token starts the checks this way

for GH_REPO in $REPOS; do
  export GH_REPO OWNER=${GH_REPO%%/*}
  api "" --silent || { blind=$((blind + 1)); continue; }
  seen=$((seen + 1))
  [ "$(api actions/variables/AGENTS_ON --jq .value)" != false ] || continue
  prs=$(gh pr list -L 100 --json number,headRefName,headRefOid,isDraft,labels,mergeable,updatedAt,autoMergeRequest \
    --jq '.[] | [.number, .headRefOid, .headRefName, .mergeable, (.isDraft or .autoMergeRequest == null), .updatedAt, ([.labels[].name] | join(" "))] | join("|")')
  while IFS='|' read -r n sha branch mergeable skip at labels; do
    [ -n "$n" ] && [ "$skip" = false ] && [[ $at < $quiet && " $labels " != *" needs-owner "* ]] || continue
    IFS='|' read -r run conclusion < <(api "actions/workflows/pr.yml/runs?event=pull_request&head_sha=$sha" --jq '.workflow_runs[0] | select(.) | "\(.id)|\(.conclusion)"')
    if [ "$mergeable" = CONFLICTING ]; then stuck "$n" retried "conflito com a branch padrão"
    elif [ -z "${run:-}" ]; then stuck "$n" "$labels" "nenhum check começou" reopen "$n"
    elif api "issues/$n/comments" --paginate --jq '.[] | select(.user.login == "github-actions[bot]") | .body' | grep -q "judged:$sha"; then
      if [[ $branch == agent/issue-* ]]; then stuck "$n" "$labels" "o autor não voltou para consertar" gh workflow run author.yml -f issue="${branch##*-}"
      elif [[ $at < $(date -u -d "-1 day" +%FT%TZ) ]]; then stuck "$n" retried "recusado há um dia e ninguém consertou"; fi
    else
      steps=$(api "actions/runs/$run/jobs" --jq '[.jobs[].steps | length] | add')
      stuck "$n" "$labels" "os checks terminaram sem decisão ($conclusion, ${steps:-0} passos; 0 passos costuma ser minuto esgotado)" gh run rerun "$run" --failed
    fi
  done <<< "$prs"
  while IFS='|' read -r n at labels; do
    [ -n "$n" ] && [[ $at < $quiet && " $labels " != *" needs-owner "* ]] && ! grep -q "|agent/issue-$n|" <<< "$prs" || continue
    stuck "$n" "$labels" "o autor morreu antes de abrir o PR" gh workflow run author.yml -f issue="$n"
  done < <(gh issue list -L 100 -l agent-ready --json number,updatedAt,labels --jq '.[] | [.number, .updatedAt, ([.labels[].name] | join(" "))] | join("|")')
  if [ "$(api "actions/workflows/after.yml/runs?per_page=1" --jq ".workflow_runs[0] | .conclusion == \"failure\" and .updated_at < \"$quiet\"")" = true ] &&
    [ -z "$(gh issue list -l needs-owner --search '"A branch padrão está vermelha" in:title' --json number --jq '.[].number')" ]; then
    gh issue create -t "A branch padrão está vermelha" -b "A última conferência depois do merge falhou e nenhum revert resolveu." -l needs-owner -a "$OWNER" && called=$((called + 1))
  fi
done
echo "repositories: $seen, unreachable: $blind, tried again: $retried, owner called: $called" >&3
