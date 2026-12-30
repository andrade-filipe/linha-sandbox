#!/usr/bin/env bash
# fake.sh <write|review>: starts the pretend Anthropic API of the sandbox and says where it answers. No model, no real login, no cost.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd) dir=$(mktemp -d)
(cd "$dir" && npm install --ignore-scripts --no-audit --no-fund --silent @copilotkit/aimock@1.62.0) # MIT, no dependencies
nohup node "$here/fake-api.mjs" "$1" "$dir" > "$dir/log" 2>&1 &
curl -s -o /dev/null --retry 20 --retry-delay 1 --retry-connrefused http://127.0.0.1:8787/ || { cat "$dir/log"; exit 1; }
echo "url=http://127.0.0.1:8787" >> "$GITHUB_OUTPUT"
