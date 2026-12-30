#!/usr/bin/env bash
# One comment, always the same one: why this commit did not pass and who moves next.
set -euo pipefail
. "$(dirname "$0")/lib.sh"
late=; [ "$CHECK" != cancelled ] || { CHECK=failure late=" porque passou do tempo"; }
decision=$(jq -r '.decision // empty' <<< "${ANSWER:-null}")
next="Sem decisão: um dos jobs quebrou ou o revisor não respondeu. O vigia tenta de novo uma vez."
[ "$BASE_REF" = "$DEFAULT" ] || next="O destino não é a branch padrão. Troque o destino e empurre de novo: os checks só valem contra ela."
issue=$(sed -nE 's|^agent/issue-([0-9]+)$|\1|p' <<< "$BRANCH")
judged=
if [ -n "$WHY" ] || [ "$decision" = ask ]; then next=owner
elif [ "$CHECK" = failure ] || [ "$decision" = reject ] || [ -n "$SPLIT" ]; then
  judged="<!-- judged:$HEAD -->"
  if [ "$ROUND" -ge 3 ]; then next=owner
  elif [ -n "$issue" ]; then next="O autor foi acordado para consertar."
  else next="Quem abriu este PR conserta e empurra de novo."; fi
elif [ "$ROUND" -gt 3 ] || { [ -n "$BRAKE" ] && [ "$decision" = approve ]; }; then next=owner; fi # green in everything else: only now it is the owner's turn
{
  echo "<!-- line-report -->$judged"
  echo "**Não entrou** (\`${HEAD:0:7}\`, rodada $ROUND de 3) · [execução]($GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID)"
  [ -z "$BRAKE" ] || printf '\n**guard:** o freio está ligado: cada entrada espera a sua aprovação.\n'
  [ -z "$WHY" ] || printf '\n**guard:** %s\n' "$WHY"
  [ -z "$SPLIT" ] || printf '\n**guard:** grande demais para uma revisão só: %s. Divida: deixe neste PR a primeira parte que fica de pé sozinha e diga no corpo o que falta.\n' "$SPLIT"
  if [ "$CHECK" = failure ]; then
    printf '\n**check** falhou%s:\n~~~~text\n' "$late"
    job=$(api "actions/runs/$GITHUB_RUN_ID/jobs" --jq 'first(.jobs[] | select(.name | endswith("/ check")) | .id)')
    api "actions/jobs/$job/logs" --allow-escape-sequences | cut -c30- | sed '/^Post job cleanup/,$d; s/~~~~//g; s/\x1b\[[0-9;]*[A-Za-z]//g' | clip 28000 end || echo '(o log não veio)'
    printf '\n~~~~\n'
  fi
  jq -r 'select(.decision and .decision != "approve") | "\n**review:** \(.summary)", (.findings[]? | "- \(.)"), (select(.decision == "ask") | "\n**Pergunta:** \(.question)\n\n**Recomendação:** \(.recommendation)")' <<< "${ANSWER:-null}" | clip 26000 # with the guard's 8000, under the 65536 of a comment
  if [ "$next" = owner ]; then printf '\n@%s, é com você: **aprovar** este commit libera%s.\n' "$OWNER" "${issue:+; para outra tentativa, comente na issue #$issue o que mudar}"
  else printf '\n%s\n' "$next"; fi
} > body.md
if grep -q 'sk-ant' body.md; then echo "<!-- line-report -->$judged O parecer tinha algo com cara de login e não foi publicado. @$OWNER, olhe a execução $GITHUB_RUN_ID." > body.md; next=owner; fi

old=$(api "issues/$PR/comments" --paginate --jq '.[] | select(.user.login == "github-actions[bot]" and (.body | startswith("<!-- line-report -->"))) | .id' | tail -1)
if [ -n "$old" ]; then api "issues/comments/$old" -X PATCH -F body=@body.md --silent; else api "issues/$PR/comments" -F body=@body.md --silent; fi
if [ "$next" = owner ]; then call_owner "$PR"
elif [ -n "$issue" ] && [ -n "$judged" ]; then gh workflow run author.yml -f issue="$issue"; fi
