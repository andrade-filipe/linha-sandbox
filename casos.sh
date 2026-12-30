# Each case: what is broken, the exit code expected, the exit code seen.
bad=0
caso() { local name=$1 want=$2; shift 2; "$@" > /tmp/caso.log 2>&1; local got=$?; [ "$got" = "$want" ] || { bad=1; tail -20 /tmp/caso.log; }; echo "$([ "$got" = "$want" ] && echo ok || echo WRONG)  $name: expected $want, got $got" | tee -a "$GITHUB_STEP_SUMMARY"; }
caso "clean tree, cheap steps" 0 ./check.sh agents fmt
caso "unknown step" 2 ./check.sh nope
yes "one more line" | head -61 >> AGENTS.md; caso "AGENTS.md over 60 lines" 1 ./check.sh agents; git checkout -q -- AGENTS.md
printf '\npub fn   badly_formatted( ) { }\n' >> relativist-core/src/lib.rs; caso "bad format" 1 ./check.sh fmt; caso "the commit hook refuses it" 1 .githooks/pre-commit; git checkout -q -- relativist-core/src/lib.rs
printf '\n#[cfg(test)]\nmod planted { #[test] fn fails() { assert_eq!(1, 2); } }\n' >> relativist-core/src/lib.rs; caso "a failing library test" 1 ./check.sh test; git checkout -q -- relativist-core/src/lib.rs
PATH=$(tr ':' '\n' <<< "$PATH" | while read -r d; do [ -x "$d/cargo-deny" ] || printf '%s:' "$d"; done) caso "a tool is missing" 2 ./check.sh deny
# the test that reads check.sh notices when a column goes away
awk '!/^step_test-streaming/' check.sh > c && cat c > check.sh; caso "the streaming column is gone" 101 cargo test -q -p relativist-core --test spec22_streaming_no_recycle it_0591_04; git checkout -q -- check.sh
exit $bad
