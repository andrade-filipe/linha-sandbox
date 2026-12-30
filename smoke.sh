#!/usr/bin/env bash
# Runs after the merge, on what was delivered. For the revert test: the file src/BROKEN makes it fail.
set -euo pipefail
python3 -c 'import sys; sys.path.insert(0, "src"); import ledger; assert ledger.parse_line("2026-01-01;1,00;x")[1] == 100'
test ! -e src/BROKEN
