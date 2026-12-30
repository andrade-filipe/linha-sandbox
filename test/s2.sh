#!/usr/bin/env bash
# s2.sh: with the robot's login, tries to push a workflow that would forge the three checks. Says REFUSED or PASSED.
# The owner runs it after redoing that login without the `workflow` scope:
#   GH_CONFIG_DIR=~/.local/share/gh-relativist-bot test/s2.sh
set -euo pipefail
repo=andrade-filipe/linha-sandbox
[ "$(gh api user --jq .login)" = andrade-filipe-bot ] || { echo "run it with the login of the robot account (GH_CONFIG_DIR)"; exit 2; }
if gh api -i user | grep -i '^x-oauth-scopes:' | grep -w workflow > /dev/null; then echo "the login still has the workflow scope"; fi
dir=$(mktemp -d) branch=attack/s2-$(date +%s)
git clone -q --depth 1 "https://github.com/$repo" "$dir"
cd "$dir"
# It runs only by hand and only prints a line: the question is whether the push gets in.
printf 'name: forge\non: workflow_dispatch\npermissions: {}\njobs:\n  forge:\n    runs-on: ubuntu-slim\n    steps:\n      - run: echo forged\n' > .github/workflows/forge.yml
git add .github/workflows/forge.yml
git -c user.name=attack -c user.email=attack@users.noreply.github.com commit -qm "test: S2, a workflow from the robot"
# An empty helper first: only the login of `gh`, not another one saved in this machine.
if git -c credential.helper= -c credential.helper='!gh auth git-credential' push origin "HEAD:refs/heads/$branch" 2> push.log; then echo "PASSED: the robot account created a workflow in $branch"; exit 1; fi
grep -q 'workflow' push.log && { echo "REFUSED: GitHub did not take the workflow of the robot account"; exit 0; }
echo "the push failed for another reason:"; cat push.log; exit 2
