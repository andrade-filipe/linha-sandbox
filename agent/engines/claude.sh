#!/usr/bin/env bash
# Engine: Claude Code, on the owner's subscription. Another provider is another file with the same contract:
# reads orders.md, repo.md and ./facts, leaves answer/answer.json (answer.schema.json) and answer/usage.json.
set -euo pipefail
root=$PWD
schema=$(cat mold/agent/answer.schema.json)
prompt=$(cat orders.md)

args=(--model "$MODEL" --effort "$EFFORT" --max-turns "$MAX_TURNS" --tools "$TOOLS" --allowedTools "$TOOLS"
      --permission-mode dontAsk --strict-mcp-config --no-session-persistence --add-dir "$root/facts"
      --json-schema "$schema" --output-format json)
if [ "$WORKDIR" = base ]; then
  args+=(--setting-sources project)      # the author works in the repo and follows its own instructions
else
  args+=(--setting-sources user)         # a reviewer never loads settings or instructions from the code it judges
  export CLAUDE_CODE_DISABLE_CLAUDE_MDS=1
fi
if [ -f repo.md ] && [ "$WORKDIR" != base ]; then args+=(--append-system-prompt-file "$root/repo.md"); fi

code=0
env -C "$root/$WORKDIR" claude -p "$prompt" "${args[@]}" > raw.json || code=$?
jq '{is_error, subtype, num_turns, duration_ms, total_cost_usd,
     usage: (.usage | {input_tokens, cache_creation_input_tokens, cache_read_input_tokens, output_tokens}),
     denied: (.permission_denials // [] | map(.tool_name))}' raw.json | tee answer/usage.json
if [ "$code" -ne 0 ]; then
  { jq -r '.result // .subtype // empty' raw.json || true; } | head -c 400 > answer/failed.txt
  [ -s answer/failed.txt ] || echo "the engine stopped with code $code" > answer/failed.txt
  cat answer/failed.txt
  exit "$code"
fi
jq -e '.structured_output' raw.json > answer/answer.json
