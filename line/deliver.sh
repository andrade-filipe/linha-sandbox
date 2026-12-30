#!/usr/bin/env bash
# Turns the author's patch into a pull request. The patch is data: nothing in it runs here.
set -euo pipefail
. "$(dirname "$0")/lib.sh"
out=$RUNNER_TEMP/out
say() { jq -r ".$1 // empty" "$out/answer.json"; }
if [ "$(say busy)" = true ]; then api "issues/$ISSUE/comments" -f body="A sua lista está cheia: não comecei. O vigia me chama quando ela baixar." --silent; exit 0; fi
ask=$(say question)
if [ -z "$ask" ] && [ ! -s "$out/change.patch" ]; then ask="O autor terminou sem mudar nada. O que falta na issue?"; fi
if [ -z "$ask" ]; then
  if grep -q 'sk-ant-[a-z]*[0-9]' "$out/change.patch"; then echo "a login is in the patch"; exit 1; fi
  git apply --index "$out/change.patch"
  if git diff --cached --name-only --no-renames | grep -i '^\.github/' > "$out/owned"; then ask="O patch mexe em .github/ e não foi publicado: $(tr '\n' ' ' < "$out/owned"). Quem faz essa mudança?"; fi
fi
if [ -n "$ask" ]; then
  printf '**Pergunta:** %s\n\n**Recomendação:** %s\n\nResponda aqui e ponha `agent-ready` de novo. O patch está na [execução](%s).\n' "$ask" "$(say recommendation)" "$GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID" > "$out/ask.md"
  api "issues/$ISSUE/comments" -F body=@"$out/ask.md" --silent
  api "issues/$ISSUE/labels/agent-ready" -X DELETE --silent
  call_owner "$ISSUE"
  exit 0
fi
export GIT_AUTHOR_NAME=line-author GIT_AUTHOR_EMAIL=line-author@users.noreply.github.com GIT_COMMITTER_NAME=line-author GIT_COMMITTER_EMAIL=line-author@users.noreply.github.com
git commit -qm "$(say title)"
git push -q origin "HEAD:refs/heads/$BRANCH"
printf '%s\n\nCloses #%s\n' "$(say body)" "$ISSUE" > "$out/body.md"
pr=$(gh pr list --head "$BRANCH" --state open --json number --jq '.[0].number // empty')
if [ -n "$pr" ]; then api "issues/$pr/labels/needs-owner" -X DELETE --silent 2> /dev/null || true
else
  gh pr create --head "$BRANCH" --title "$(say title)" --body-file "$out/body.md"
  "$(dirname "$0")/arm.sh" "$BRANCH"
fi
