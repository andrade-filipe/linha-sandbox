#!/usr/bin/env bash
# Puts the tree that the model left over a clean checkout and writes the patch. Nothing in the tree runs here.
set -euo pipefail
# The same names that `write` leaves out of the tar stay as they were.
find . -mindepth 1 \( -path ./.line -o -name .git -o -name node_modules -o -name target \) -prune -o ! -type d -exec rm -f {} +
find . -mindepth 1 \( -path ./.line -o -name .git \) -prune -o -type d -empty -delete
# "data" refuses a path or a link that leaves this folder, and devices.
python3 -I -c 'import sys, tarfile; tarfile.open(sys.argv[1]).extractall(".", filter="data")' "$RUNNER_TEMP/in/tree.tar"
git add -A -- . ':(exclude).line'
mkdir -p "$RUNNER_TEMP/out" && git diff --cached --binary --no-renames HEAD > "$RUNNER_TEMP/out/change.patch"
if grep -q 'sk-ant-[a-z]*[0-9]' "$RUNNER_TEMP/out/change.patch"; then echo "a login is in the patch: nothing is published"; exit 1; fi
