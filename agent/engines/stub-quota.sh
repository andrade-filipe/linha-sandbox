#!/usr/bin/env bash
# Engine for testing a full quota: it stops the way Claude Code stops when the plan's limit is reached.
echo "You've hit your usage limit" > answer/failed.txt
exit 1
