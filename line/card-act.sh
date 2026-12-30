#!/usr/bin/env bash
# The only step of a card that writes, and it has no model. One card, one thing: a comment, an issue or nothing.
# Needs CARD, ERROR, DOES, ASKS, WRITES, LABEL, PROMPT, NUMBER, PR, REHEARSAL, OWNER, GH_TOKEN, GH_REPO.
set -euo pipefail
f=$RUNNER_TEMP/in/facts.txt a=$RUNNER_TEMP/in/answer.json
say() { echo "$CARD: $*" | tee -a "$GITHUB_STEP_SUMMARY"; }
comment() { gh api "repos/$GH_REPO/issues/$1/comments" -F "body=@$2" --silent; }
rehearse() { # <what happened> [body]: every rehearsal shows on the pull request, the silent ones too
  [ -n "$PR" ] || return 0
  { printf '**Ensaio de `%s`**%s: %s. Nada mais foi escrito.\n\n' "$CARD" "${NUMBER:+ sobre #$NUMBER}" "$1"; cat "${2:-/dev/null}"; } > rehearsal.md
  comment "$PR" rehearsal.md
}
stop() { say "$1"; rehearse "$1"; exit "${2:-0}"; }

[ -f "$f" ] || stop "não rodou: ${ERROR:-o script falhou, veja a execução}"
[ -s "$f" ] || stop "o script não imprimiu nada, então nenhum modelo roda"
if [ -z "$PROMPT" ]; then jq -n --arg t "$DOES" --rawfile b "$f" '{silent: false, title: $t, body: $b, owner: false}' > "$a"; fi
jq -e .title "$a" > /dev/null 2>&1 || stop "o modelo não respondeu" 1
[ "$(jq -r .silent "$a")" != true ] || stop "o modelo olhou e ficou calado"

safe='gsub("&(?=#|commat)"; "&amp;") | gsub("@"; "@\u200b")' # no text of a model or of a stranger notifies anybody
title=$(jq -r ".title | $safe | gsub(\"\\\\s+\"; \" \") | .[:200]" "$a")
{ echo "<!-- auto:$CARD -->"
  jq -r ".body | $safe | if length > 60000 then .[:60000] + \"\\n\\n(cortado aqui: o GitHub aceita 65536 caracteres)\" else . end" "$a"
  printf '\n<sub>automação `%s` · [execução](%s)</sub>\n' "$CARD" "$GITHUB_SERVER_URL/$GH_REPO/actions/runs/$GITHUB_RUN_ID"; } > body.md
! grep -q 'sk-ant' body.md || stop "a resposta tinha algo com cara de login e não foi publicada" 1
{ echo "## $title"; cat body.md; } | tee -a "$GITHUB_STEP_SUMMARY"
owner=false
[ "$ASKS" = never ] || owner=$(jq -r .owner "$a")
if [ "$REHEARSAL" != false ]; then
  { echo "## $title"; cat body.md; } > shown.md
  rehearse "sairia em \`$WRITES\`$([ "$owner" != true ] || echo ", chamando o dono")" shown.md
  exit 0
fi

case $WRITES in
  summary) exit 0 ;;
  comment) [ -n "$NUMBER" ] || stop "sem número: não há onde comentar"; to=$NUMBER; comment "$to" body.md ;;
  issue) # one open issue per card, rewritten in place; never one that a person opened
    gh label create "auto:$CARD" --color C5DEF5 2> /dev/null || true
    to=$(gh api "repos/$GH_REPO/issues?state=open&labels=auto:$CARD" --jq 'first(.[] | select((.pull_request | not) and .user.login == "github-actions[bot]") | .number)')
    if [ -n "$to" ]; then
      ! gh api "repos/$GH_REPO/issues/$to" --jq '.labels[].name' | grep -x agent-ready > /dev/null || stop "a issue #$to ainda está com o autor, então não a reescrevi"
      gh api "repos/$GH_REPO/issues/$to" -X PATCH -f "title=$title" -F body=@body.md --silent
      LABEL= # the label that chains goes on once: a rewrite does not wake anybody
    else to=$(gh issue create --title "$title" --body-file body.md --label "auto:$CARD"); to=${to##*/}; fi
    say "escreveu na issue #$to" ;;
esac
if [ "$owner" = true ]; then # waiting for a decision: nothing chains
  gh api "repos/$GH_REPO/issues/$to/labels" -f 'labels[]=needs-owner' --silent
  gh api "repos/$GH_REPO/issues/$to/assignees" -f "assignees[]=$OWNER" --silent
elif [ -n "$LABEL" ]; then
  gh label create "$LABEL" 2> /dev/null || true
  gh api "repos/$GH_REPO/issues/$to/labels" -f "labels[]=$LABEL" --silent
  # What the token of the job does starts no workflow: the author has to be called.
  [ "$LABEL" != agent-ready ] || gh workflow run author.yml -f "issue=$to"
fi
