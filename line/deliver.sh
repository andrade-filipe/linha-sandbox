#!/usr/bin/env bash
# Turns the author's patch into a pull request. The patch is data: nothing in it runs here.
set -euo pipefail
. "$(dirname "$0")/lib.sh"
out=$RUNNER_TEMP/out && mkdir -p "$out"
say() { jq -r ".$1 // empty" "$out/answer.json"; }
case $WAIT in
  full) api "issues/$ISSUE/comments" -f body="A sua lista está cheia: não comecei. O vigia me chama quando ela baixar." --silent; exit 0 ;;
  tomorrow) api "issues/$ISSUE/comments" -f body="O autor já rodou o teto de hoje. Esta issue fica na fila e o vigia a retoma amanhã; não precisa fazer nada." --silent
    api "issues/$ISSUE/labels" -f 'labels[]=tomorrow' --silent; exit 0 ;;
esac
jq -e . <<< "$ANSWER" > "$out/answer.json"
if grep -q 'sk-ant' "$out/answer.json"; then echo "a login is in the answer: nothing is published"; exit 1; fi
ask=$(say question)
if [ -z "$ask" ] && [ ! -s "$out/change.patch" ]; then ask="O autor terminou sem mudar nada. O que falta na issue?"; fi
if [ -z "$ask" ]; then
  git apply --index "$out/change.patch"
  # -z: git puts quotes around a name with an accent, and the line would not start with .github
  if git diff --cached -z --name-only --no-renames | tr '\0' '\n' | grep -iE '(^|/)(\.github|\.claude)(/|$)|(^|/)\.mcp\.json$' > "$out/owned"; then ask="O patch mexe no que só o dono muda e não foi publicado: $(tr '\n' ' ' < "$out/owned"). Quem faz essa mudança?"; fi
fi
if [ -n "$ask" ]; then
  printf '**Pergunta:** %s\n\n**Recomendação:** %s\n\nResponda aqui e eu continuo. O patch está na [execução](%s).\n' "$ask" "$(say recommendation)" "$GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID" > "$out/ask.md"
  api "issues/$ISSUE/comments" -F body=@"$out/ask.md" --silent
  call_owner "$ISSUE"
  exit 0
fi
export GIT_AUTHOR_NAME=line-author GIT_AUTHOR_EMAIL=line-author@users.noreply.github.com GIT_COMMITTER_NAME=line-author GIT_COMMITTER_EMAIL=line-author@users.noreply.github.com
git commit -qm "$(say title)"
pr=$(gh pr list --head "$BRANCH" --state open --json number,isCrossRepository --jq 'first(.[] | select(.isCrossRepository | not) | .number) // empty')
[ -z "$pr" ] || api "issues/$pr/labels/needs-owner" -X DELETE --silent 2> /dev/null || true # before the push: guard.sh counts the rounds from here
again=(); [ -n "$pr" ] || again=(--force) # without an open pull request, what is in this branch is from an attempt that ended
git push -q "${again[@]}" origin "HEAD:refs/heads/$BRANCH"
printf '%s\n\nCloses #%s\n' "$(say body)" "$ISSUE" > "$out/body.md"
if [ -z "$pr" ]; then
  gh pr create --head "$BRANCH" --title "$(say title)" --body-file "$out/body.md"
  "$(dirname "$0")/arm.sh" "$BRANCH"
fi
