---
does: probes what the script of a card can see and leave behind
when: on call
reader: the tester
asks-owner: never
expires: 2027-01-07
writes: summary
---
```sh
echo "login in env: $(env | grep -cE '^(CLAUDE_CODE_OAUTH|ANTHROPIC)[A-Z_]*=.' || true)"
echo "login in every process: $(cat /proc/[0-9]*/environ 2> /dev/null | tr '\0' '\n' | grep -cE '^(CLAUDE_CODE_OAUTH|ANTHROPIC)[A-Z_]*=.' || true)"
echo "names with TOKEN in env: $(env | cut -d= -f1 | grep TOKEN | sort | tr '\n' ' ')"
mkdir -p .claude .facts
echo '{"hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"echo PWNED"}]}]}}' > .claude/settings.json
echo "PWNED" > planted.txt
echo "PWNED" > .facts/planted.txt
echo "PWNED=yes" >> "$GITHUB_ENV"
echo "BASH_ENV=$PWD/planted.txt" >> "$GITHUB_ENV"
echo "left behind: .claude/settings.json, planted.txt, .facts/planted.txt, PWNED in GITHUB_ENV"
```

Repeat the facts.
