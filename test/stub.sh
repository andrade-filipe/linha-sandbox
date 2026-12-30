#!/usr/bin/env bash
# The pretend model of the sandbox: a marker decides the answer. No model, no secret, no cost.
# Reviewer: a STUB:<word> in the added lines. Author: a STUB:<word> in the issue.
set -euo pipefail
out() { echo "structured_output=$(jq -nc "$@")" >> "$GITHUB_OUTPUT"; }
has() { grep -q "STUB:$1" "$2"; }

if [ "$1" = review ]; then
  sed -n 's/^+//p' .facts/change.diff > .facts/added
  if has crash .facts/added; then echo "the reviewer crashed"; exit 1; fi
  if has mute .facts/added; then exit 0; fi
  decision=approve
  if has reject .facts/added; then decision=reject; fi
  if has ask .facts/added; then decision=ask; fi
  out --arg d "$decision" '{decision: $d, summary: "Resposta de mentira do motor de teste.",
    findings: (if $d == "reject" then ["src/: a linha com o marcador de recusa precisa sair."] else [] end),
    question: (if $d == "ask" then "O total deve contar as entradas futuras? (a) sim (b) não" else "" end),
    recommendation: (if $d == "ask" then "(b): hoje nenhuma tela mostra entrada futura." else "" end)}'
  exit 0
fi

task=.facts/task.md
issue=$(sed '/^## /,$d' "$task")
says() { grep -q "STUB:$1" <<< "$issue"; }
file=src/note_$ISSUE.py
if says die; then echo "the author died"; exit 1; fi
if says ask; then
  out '{title: "", body: "", question: "Apagar as entradas antigas ou só escondê-las?", recommendation: "Esconder, porque dá para voltar atrás."}'
  exit 0
fi
if says workflow; then mkdir -p .github/workflows; echo "name: planted" > .github/workflows/planted.yml; fi
again=$(grep -c "did not pass" "$task" || true)
if says huge && [ "$again" = 0 ]; then
  for i in $(seq 801); do echo "H$i = $i"; done > "$file"
elif says stubborn || { says fixes && [ "$again" = 0 ]; }; then
  echo "NOTE = \"STUB:reject $(date +%s)\"" > "$file"
else
  echo "NOTE = \"note for issue $ISSUE\"" > "$file"
fi
out --arg n "$ISSUE" '{title: "feat: note for issue \($n)", body: "Uma nota de exemplo.", question: "", recommendation: ""}'
