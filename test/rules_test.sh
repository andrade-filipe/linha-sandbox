#!/usr/bin/env bash
# rules_test.sh: guard.sh, report.sh, facts.sh, deliver.sh, watch.sh and card-act.sh on small cases, with GitHub replaced by files. No network, no secret.
set -uo pipefail
line=$(cd "$(dirname "$0")/../line" && pwd) dir=$(mktemp -d) bad=0 code=0
mkdir "$dir/bin"
cat > "$dir/bin/gh" <<'E'
#!/usr/bin/env bash
# `gh api <path>` answers from $FAKE/<path, / as _>.json with the real jq; the lists come from their own files. Every call goes to $FAKE/calls.
echo "gh $*" | tr '\n' ' ' >> "$FAKE/calls"; echo >> "$FAKE/calls"
file= filter=. path=
case "$1 $2" in "pr list") file=$FAKE/pr_list.json ;; "issue list") file=$FAKE/issue_list.json ;; "pr view") file=$FAKE/pr_view.json ;; api\ *) ;; *) exit 0 ;; esac
while [ $# -gt 0 ]; do case $1 in
  --jq) filter=$2; shift ;; -l) file=$FAKE/issue_list_$2.json; shift ;; --head) file=$FAKE/pr_list_head.json; shift ;; --app) exit 0 ;;
  -H | -f | -F | -X | -B | -L | --json | --state) shift ;; api | --paginate | --silent | --allow-escape-sequences) ;; *) [ -n "$path" ] || path=$1 ;;
esac; shift; done
if [ -z "$file" ]; then path=${path#repos/}; path=${path#\{owner\}/\{repo\}}; path=${path#o/r}; path=${path#/}; file=$FAKE/$(tr '/' '_' <<< "${path%%\?*}").json; fi
if [ -f "$file.http" ]; then echo "gh: no (HTTP $(cat "$file.http"))" >&2; exit 1; fi
[ ! -f "$file" ] || jq -r "$filter" "$file"
E
printf '#!/bin/sh\nexit 0\n' | tee "$dir/bin/curl" > "$dir/bin/sha256sum"
printf '#!/bin/sh\nprintf "#!/bin/sh\\n! grep -aq AKIA\\n" > gitleaks\nchmod +x gitleaks\n' > "$dir/bin/tar" # stands for the download of gitleaks
chmod +x "$dir/bin/"*
export PATH=$dir/bin:$PATH GH_REPO=o/r OWNER=owner PR=1 AGENTS_ON=true BASE_REF=main DEFAULT=main GITHUB_SERVER_URL=u GITHUB_REPOSITORY=o/r GITHUB_RUN_ID=9
fresh() { FAKE=$(mktemp -d "$dir/f-XXXX"); export FAKE GITHUB_OUTPUT=$FAKE/output GITHUB_STEP_SUMMARY=$FAKE/summary RUNNER_TEMP=$FAKE/tmp; mkdir "$RUNNER_TEMP"; cd "$FAKE" || exit 2; touch calls output log; }
repo() { git init -q -b main . && git config user.name t && git config user.email t@t; }
ok() { # <name> <0 when as it should>
  if [ "$2" = 0 ]; then echo "rules: $1: as it should"; else echo "rules: $1: WRONG"; tail -3 "$FAKE/log"; tail -5 "$FAKE/calls"; bad=1; fi
}
no() { if "$@"; then return 1; fi; }

# guard.sh, on what `change` does over `base`
guard() {
  fresh; echo "${runs:-{\"workflow_runs\":[]\}}" > actions_workflows_pr.yml_runs.json; echo '[]' > rules_branches_main.json; echo '[]' > pulls_1_reviews.json; echo "${events:-[]}" > issues_1_events.json
  mkdir -p r/.github r/tests r/src; cd r || exit 2; repo
  printf '/.github/ @o\nCLAUDE.md @o\n.mcp.json @o\n' > .github/CODEOWNERS; base; git add -A; git commit -qm base; "$1"; git add -A; git commit -qm change
  BASE=$(git rev-parse HEAD^) HEAD=$(git rev-parse HEAD) BRANCH=x CREATED=2026-12-30 AUTHOR=robot MAX_LINES=800 MAX_TOTAL=3000 GITHUB_WORKSPACE=$PWD bash "$line/guard.sh" > ../log 2>&1; code=$?
  cd ..
}
png() { printf '\211PNG\r\n\032\n\0\0%s\0\n' "$1"; }
base() { png a > src/logo.png; { printf 'import unittest\nclass T(unittest.TestCase):\n'; for i in 1 2 3 4 5; do echo "    def test_v$i(self): self.assertEqual($i, $i)"; done; } > tests/test_a.py; }
plain() { echo 'A = 1' > src/a.py; }
image() { plain; png b > src/logo.png; }
secret() { echo "T = \"AKIA""Z7QJ4XW2NB5TQ3MD\"" > src/a.py; png b > src/logo.png; }
login() { echo "T = 'sk-""ant-oat01-FAKE'" > src/a.py; printf 'caf\351\n' > src/note.txt; }
vanish() { sed -i '/test_v[2345]/d' tests/test_a.py; png b > src/logo.png; }
renamed_skip() { sed -i '1i from unittest import skip as later' tests/test_a.py; }
servers() { echo '{}' > src/.mcp.json; }
hook() { mkdir src/.claude; echo '{}' > src/.claude/settings.json; }
guard image;        ok "a good change with an image enters" $code
guard secret;       grep -q 'cara de segredo' output; ok "a secret beside an image" $?
guard login;        grep -q 'cara de segredo' output; ok "a login beside another encoding" $?
guard vanish;       grep -q 'no saldo' output; ok "tests that vanish beside an image" $?
guard renamed_skip; grep -q 'silencia teste' output; ok "a skip under another name" $?
guard servers;      grep -q 'só o dono muda' output; ok ".mcp.json in any folder" $?
guard hook;         grep -q 'só o dono muda' output; ok ".claude in any folder, with no line in CODEOWNERS" $?
few=$(declare -f base)
base() { for i in $(seq 3000); do echo "def test_case_number_${i}_of_the_suite(): pass"; done > tests/test_a.py; }
wipe() { echo 'x = 1' > tests/test_a.py; }
guard wipe;         [ $code = 1 ] && grep -q '^why=tira 3000 teste.*cortado aqui' output && [ "$(wc -c < output)" -lt 10000 ]; ok "thousands of tests that vanish: refused, with the reason and the cut in it" $?
eval "$few"
red() { echo "{\"id\":$1,\"head_sha\":\"$1\",\"display_title\":\"$2\",\"actor\":{\"login\":\"x\"}}"; }
runs="{\"workflow_runs\":[$(red 1 '#1 a'),$(red 2 'draft #1 a'),$(red 3 '#1 draft #1')]}"
guard plain;        grep -qx 'round=3' output; ok "a draft is not a round, and a title cannot say it is one" $?
left() { echo "[{\"event\":\"unlabeled\",\"label\":{\"name\":\"needs-owner\"},\"actor\":{\"login\":\"$1\"},\"created_at\":\"2026-12-31T00:00:00Z\"}]"; }
events=$(left owner)
guard plain;        grep -q 'created=>=2026-12-31' calls; ok "the owner starts the count again" $?
events=$(left robot)
guard plain;        no grep -q 'created=>=2026-12-31' calls; ok "another account does not" $?

# report.sh
report() { # <check> <round> <answer> [brake]
  fresh; echo '[]' > issues_1_comments.json; echo '{"jobs":[{"name":"line / check","id":5}]}' > actions_runs_9_jobs.json
  HEAD=abcdef123 CHECK=$1 WHY='' SPLIT='' ROUND=$2 ANSWER=$3 BRANCH=agent/issue-5 BRAKE=${4:-} bash "$line/report.sh" > log 2>&1
}
reject='{"decision":"reject","summary":"s","findings":[]}' approve='{"decision":"approve","summary":"s","findings":[]}'
woke() { grep -q 'workflow run author' calls; }
called() { grep -q 'labels\[\]=needs-owner' calls; }
report cancelled 1 "";         grep -q 'passou do tempo' body.md && woke; ok "a check out of time goes back to the author" $?
report success 3 "$reject";    grep -q 'comente na issue #5' body.md && called && no woke; ok "the third refusal says how to try again" $?
report success 4 "";           called; ok "past the third round, the owner" $?
report success 1 "$reject" 1;  woke && no called; ok "with the brake, a refusal still goes to the author" $?
report success 1 "$approve" 1; called; ok "with the brake, a green one goes to the owner" $?

# facts.sh
facts() {
  fresh; repo; git commit -q --allow-empty -m t; echo '[]' > pulls_1_reviews.json; echo '[]' > pulls_1_commits.json
  env BASE=HEAD HEAD=HEAD CHECK=success ROUND=1 RENAMED='' "$@" bash "$line/facts.sh" > log 2>&1; code=$?
}
facts DRAFT=true GUARD=success UPDATE='' BRAKE='' OTHER='';                [ $code != 0 ] && grep -q rascunho log; ok "a draft calls no model" $?
facts DRAFT=false GUARD=failure UPDATE=semver-patch BRAKE=1 OTHER='';      grep -q '"decision":"approve"' output; ok "Dependabot under the brake is judged" $?
facts DRAFT=false GUARD=failure UPDATE=semver-patch BRAKE=1 OTHER=secret;  no [ $code = 0 ]; ok "Dependabot with another reason is not" $?

# deliver.sh
deliver() { # <file the author wrote>
  fresh; repo; git commit -q --allow-empty -m t; mkdir -p tmp/out "$(dirname "$1")"; echo x > "$1"; git add "$1"; git diff --cached > tmp/out/change.patch; git reset -q --hard
  echo '[{"number":8,"isCrossRepository":true}]' > pr_list_head.json
  WAIT='' ANSWER='{"title":"t","body":"b","question":"","recommendation":""}' ISSUE=5 BRANCH=agent/issue-5 APP=1 bash "$line/deliver.sh" > log 2>&1
}
asked() { grep -q 'issues/5/comments' calls && no grep -q 'pr create' calls; }
deliver .claude/settings.json; asked; ok "a patch in .claude is not published" $?
deliver src/.mcp.json;         asked && no grep -q 'agent-ready -X DELETE' calls; ok "nor in .mcp.json, and the issue stays with the author" $?
fresh; repo; git commit -q --allow-empty -m t; git init -q --bare o.git; git remote add origin o.git; mkdir -p tmp/out; echo x > a; git add a; git diff --cached > tmp/out/change.patch; git reset -q --hard
echo '[{"number":8,"isCrossRepository":true}]' > pr_list_head.json
WAIT='' ANSWER='{"title":"t","body":"b","question":"","recommendation":""}' ISSUE=5 BRANCH=agent/issue-5 APP=1 bash "$line/deliver.sh" > log 2>&1
grep -q 'pr create' calls; ok "a stranger's fork with the same branch name does not take the place" $?

# watch.sh
old=2026-12-01T00:00:00Z
watch() { # <pull requests> <issues agent-ready> <run of pr.yml> [run of after.yml] [closed pull requests of the issue]
  fresh; echo '{"default_branch":"main"}' > .json; echo "{\"value\":\"${on:-true}\"}" > actions_variables_AGENTS_ON.json; [ -z "${http:-}" ] || echo "$http" > actions_variables_AGENTS_ON.json.http; echo '[]' > issues.json
  echo "$1" > pr_list.json; echo "$2" > issue_list_agent-ready.json; echo "{\"workflow_runs\":[$3]}" > actions_workflows_pr.yml_runs.json; echo "{\"workflow_runs\":[${4:-}]}" > actions_workflows_after.yml_runs.json
  echo "${5:-[]}" > pr_list_head.json; echo '{"mergeStateStatus":"BLOCKED"}' > pr_view.json
  echo "[{\"event\":\"labeled\",\"label\":{\"name\":\"agent-ready\"},\"created_at\":\"$old\"}]" > issues_5_events.json
  REPOS=o/r GITHUB_REPOSITORY=o/central MINUTES=45 bash "$line/watch.sh" > log 2>&1; code=$?
}
pr() { echo "[{\"number\":1,\"headRefOid\":\"abc\",\"headRefName\":\"$1\",\"mergeable\":\"MERGEABLE\",\"isDraft\":${3:-false},\"isCrossRepository\":${4:-false},\"autoMergeRequest\":$2,\"updatedAt\":\"$old\",\"labels\":[]}]"; }
waits() { echo "{\"number\":$1,\"updatedAt\":\"$old\",\"labels\":[{\"name\":\"agent-ready\"}${2:-}]}"; }
run() { echo "{\"id\":9,\"conclusion\":\"$1\",\"updated_at\":\"$old\"}"; }
tired=',{"name":"retried"}'
watch "$(pr mine/x null)" '[]' "$(run success)";             grep -q 'pr merge 1 --auto' calls; ok "green and not armed: armed once" $?
watch "$(pr mine/x null)" '[]' "$(run failure)";             no grep -q 'pr merge 1\|issues/1/comments -f' calls; ok "red and not armed: somebody is at work" $?
watch "$(pr mine/x '{}')" '[]' "$(run success)";             grep -q 'diz BLOCKED' calls; ok "green and armed that does not enter: says why" $?
watch "$(pr mine/x null true)" '[]' "$(run success)";        no grep -q 'pr merge 1' calls; ok "a draft is left alone" $?
watch "$(pr agent/issue-5 null false true)" '[]' "$(run success)"; no grep -q 'pr merge 1' calls; ok "a fork is left alone" $?
watch '[]' "[$(waits 5 "$tired"),$(waits 6 "$tired"),$(waits 7 "$tired")]" ""; [ "$(grep -c 'issue create' calls)" = 1 ] && no grep -q 'issues/5/comments' calls; ok "three dead authors, one warning" $?
watch '[]' "[$(waits 5 "$tired")]" "";                       grep -q 'issues/5/comments -f' calls; ok "one dead author, its own warning" $?
watch '[]' "[$(waits 5)]" "" "" '[{"mergedAt":null,"closedAt":"2026-12-02T00:00:00Z","isCrossRepository":false}]'; grep -q 'agent-ready -X DELETE' calls && no woke; ok "a pull request closed by the owner ends the work" $?
watch '[]' '[]' "" "$(run cancelled)";                       grep -q 'issue create -t A branch' calls; ok "the check after the merge ran out of time: the owner knows" $?
watch '[]' '[]' "" "$(run success)";                         no grep -q 'issue create' calls; ok "and a green one says nothing" $?
http=403
watch "$(pr mine/x null)" "[$(waits 5)]" "$(run success)";   [ $code = 1 ] && grep -q 'unreachable: 1' log && no grep -q ' -f \|pr merge\|workflow run' calls; ok "AGENTS_ON that cannot be read: nothing is touched, and the run is red" $?
http=404
watch "$(pr mine/x null)" '[]' "$(run success)";             [ $code = 0 ] && grep -q 'pr merge 1 --auto' calls; ok "AGENTS_ON that does not exist: on" $?
unset http; on=false
watch "$(pr mine/x null)" "[$(waits 5)]" "$(run success)";   [ $code = 0 ] && no grep -q ' -f \|pr merge\|workflow run' calls; ok "AGENTS_ON=false: nothing is touched" $?

# task.sh
task() { # <runs that worked today> <runs that were skipped> [runs that ended before the model]
  echo '{"state":"open","title":"t","body":"b","user":{"login":"owner"},"labels":[{"name":"agent-ready"}]}' > issues_7.json; echo '[]' | tee issues.json issues_7_comments.json issues_8_comments.json > pulls_8_reviews.json
  echo '[{"event":"labeled","label":{"name":"agent-ready"},"actor":{"login":"owner"},"created_at":"2026-12-30T10:00:00Z"}]' > issues_7_events.json
  jq -n --argjson a "$1" --argjson b "$2" --argjson c "${3:-0}" '{workflow_runs: ([range($a + $c) | {id: ., conclusion: "success"}] + [range($b) | {id: ., conclusion: "skipped"}])}' > actions_workflows_author.yml_runs.json
  for i in $(seq 0 $(($1 + ${3:-0} - 1))); do jq -n --arg c "$([ "$i" -lt "$1" ] && echo success || echo skipped)" '{jobs: [{name: "line / write", steps: [{name: "Run .line/line/isolate.sh", conclusion: $c}]}]}' > "actions_runs_${i}_jobs.json"; done
  STARTERS='[]' ISSUE=7 BRANCH=agent/issue-7 MAX_PER_DAY=6 bash "$line/task.sh" > log 2>&1; code=$?
}
today() { fresh; repo; git commit -q --allow-empty -m t; task "$@"; }
today 6 0 1; grep -qx 'wait=tomorrow' output; ok "the seventh author of the day waits for tomorrow" $?
today 5 0 4; [ $code = 0 ] && no grep -q wait output; ok "a run that ended before the model does not count" $?
today 6 9; [ $code = 0 ] && no grep -q wait output; ok "a skipped run does not count" $?
again() { # <file in the branch of the author>: its second round
  fresh; repo; git commit -q --allow-empty -m t; mkdir -p "$(dirname "$1")"; echo x > "$1"; git add -f "$1"; git commit -qm round; git update-ref refs/remotes/origin/agent/issue-7 HEAD; git reset -q --hard HEAD^
  echo '[{"number":8,"isCrossRepository":false}]' > pr_list_head.json; task 1 0
}
again src/a.py;              [ $code = 0 ] && [ -f src/a.py ]; ok "the second round starts from the branch of the author" $?
for f in .claude/settings.json .github/actions/setup/action.yml .line/line/isolate.sh .facts/task.md; do
  again "$f"; [ $code = 1 ] && no grep -qsx x "$f" && grep -q 'only the owner goes on' log; ok "nor brings $f into the folder of the model" $?
done

# card-act.sh
fresh; mkdir -p tmp/in; echo hello > tmp/in/facts.txt; echo '[{"number":7,"user":{"login":"owner"}}]' > issues.json
CARD=x ERROR='' DOES=d ASKS=never WRITES=issue LABEL='' PROMPT='' NUMBER='' PR='' REHEARSAL=false bash "$line/card-act.sh" > log 2>&1
grep -q 'issue create' calls && no grep -q 'issues/7 -X PATCH' calls; ok "a card does not rewrite the issue of a person" $?
exit $bad
