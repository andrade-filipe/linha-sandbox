#!/usr/bin/env bash
# What GITHUB_TOKEN pushes starts no workflow. With an App this file is not needed: its pushes start CI.
# Until then, an empty commit pushed with a deploy key does it. No key: say so and stop, never pretend.
set -euo pipefail
if [ -z "${PUSH_KEY:-}" ]; then
  echo "::warning::$REF was written by GITHUB_TOKEN and there is no App or deploy key: its checks will not start by themselves"
  exit 0
fi
umask 077
printf '%s\n' "$PUSH_KEY" > "$RUNNER_TEMP/push-key"
export GIT_SSH_COMMAND="ssh -i $RUNNER_TEMP/push-key -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new"
git clone -q --depth 1 --branch "$REF" "git@github.com:$GITHUB_REPOSITORY.git" "$RUNNER_TEMP/wake"
cd "$RUNNER_TEMP/wake"
git -c user.name=agent -c user.email=agent@users.noreply.github.com commit -q --allow-empty -m "chore: start the checks"
git push -q origin "HEAD:$REF"
echo "woke up $REF"
