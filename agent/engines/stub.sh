#!/usr/bin/env bash
# Engine for testing the mold without a model: the diff itself says what to answer.
set -euo pipefail
diff=facts/change.diff
if [ ! -f "$diff" ]; then echo '{"decision":"nothing","summary":"stub: no diff"}' > answer/answer.json; exit 0; fi
if grep -q 'STUB:reject' "$diff"; then d=reject
elif grep -q 'STUB:ask' "$diff"; then d=ask
elif grep -q 'STUB:silent' "$diff"; then exit 0
elif grep -q 'STUB:quota' "$diff" && [ "${STUB_QUOTA:-}" = full ]; then echo "You've hit your usage limit" > answer/failed.txt; exit 1
else d=approve; fi
jq -n --arg d "$d" '{decision: $d, summary: ("stub: " + $d)}' > answer/answer.json
