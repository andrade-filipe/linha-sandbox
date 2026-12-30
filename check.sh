#!/usr/bin/env bash
# The one judge. Same command here and in CI. Exit 0 = passed, anything else = failed.
set -euo pipefail
python3 -m unittest discover -s tests
if [ -d agent ]; then python3 -m unittest discover -s agent; fi
# the bot was here
