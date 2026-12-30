#!/usr/bin/env bash
# The one judge. Same command here and in CI. Exit 0 = passed, anything else = failed.
set -euo pipefail
cd "$(dirname "$0")"
# -P: a unittest.py planted at the root must not replace the real one.
python3 -P -m unittest discover -s tests

# touched
