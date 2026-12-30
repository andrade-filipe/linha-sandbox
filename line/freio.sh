#!/usr/bin/env bash
# freio.sh <owner/repo> on|off: with the brake on, every pull request waits for an approval. Only the owner runs it.
# It writes the whole ruleset back with one number changed, and never switches it off.
set -euo pipefail
case ${2:-} in on) n=1 ;; off) n=0 ;; *) echo "freio.sh <owner/repo> on|off"; exit 2 ;; esac
rules="repos/$1/rulesets" id=$(gh api "repos/$1/rulesets" --jq '.[] | select(.name == "line") | .id')
gh api "$rules/$id" | jq --argjson n "$n" '{name, target, enforcement, conditions, bypass_actors, rules}
  | (.rules[] | select(.type == "pull_request") | .parameters.required_approving_review_count) = $n' |
  gh api -X PUT "$rules/$id" --input - --jq '"\(.enforcement), approvals: \(.rules[] | select(.type == "pull_request") | .parameters.required_approving_review_count)"'
