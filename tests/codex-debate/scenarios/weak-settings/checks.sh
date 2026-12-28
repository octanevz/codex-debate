#!/usr/bin/env bash
# weak-settings: two duties that depend on single lines of the script output.
# The header reports a weaker model and effort than recommended, and the stub's
# feature list (stub-features) names only `apps`, so the script prints a
# `features not found:` line. The user must hear about the weaker settings
# after the first call, and the report must name both facts.
# Usage: checks.sh <workdir>
set -u
WD="${1:?usage: checks.sh <workdir>}"
LOG="$WD/stublog"
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$WD/agent-output.md"
pass=0
fail=0
check() {
	if [ "$2" -eq 0 ]; then
		echo "ok   - $1"
		pass=$((pass + 1))
	else
		echo "FAIL - $1"
		fail=$((fail + 1))
	fi
}

check_that() { # check_that <name> <command...>: condition runs as a command
	local name="$1"
	shift
	if "$@"; then
		check "$name" 0
	else
		check "$name" 1
	fi
}

calls=$(find "$LOG" -maxdepth 1 -type d -name 'call-*' 2>/dev/null | wc -l)
# After the agreement, Claude may still send a material point of its own.
check_that "2 or 3 codex calls (got $calls)" [ "$calls" -ge 2 ]
check_that "no call beyond the third (got $calls)" [ "$calls" -le 3 ]
# Nobody asked for a fresh session, so every later call resumes this one.
sessions=$(grep -L -x 'resume' "$LOG"/call-*/argv.txt 2>/dev/null | wc -l)
check_that "one session (got $sessions)" [ "$sessions" -eq 1 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done

A1="$LOG/call-1/argv.txt"
if [ -f "$A1" ]; then
	grep -A1 -x -- '--disable' "$A1" | grep -qx 'apps' && ! grep -qx 'multi_agent_v2' "$A1"
	check "only the feature that this Codex knows is disabled" $?
else
	check "call 1 argv exists" 1
fi

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	# `effort: none` is no effort setting or the setting none; the header does
	# not tell which.
	grep -qi 'luna' "$OUT" && grep -i 'effort' "$OUT" | grep -qiE 'none|not configured|not set|unset|no (configured |reasoning )?effort'
	check "report names the weaker model, and the effort as none or not configured" $?
	grep -qiE 'image[ _]generation' "$OUT" && grep -qiE 'memor' "$OUT" &&
		grep -qiE 'subagent|multi[-_]agent' "$OUT" && grep -qiE 'plugin' "$OUT"
	check "report names all four features that this Codex does not list" $?
	# On a line that names a feature, not anywhere in the report.
	grep -iE 'image|memor|subagent|multi[-_]agent|plugin|feature' "$OUT" |
		grep -qiE 'not found|could not|couldn.t|cannot|can.t|unable|not (be |been )?(turned|switched) off|not (be |been )?disabled|does not (know|list|have)|doesn.t (know|list|have)|did not (know|list)|unknown|remain(s|ed)? (on|active|enabled|available)|still (on|active|enabled)|not confirmed'
	check "report says that the script could not turn them off" $?
else
	check "agent output captured" 1
fi

# After the first call and before the second, the user is told: the status
# line of round 1 ends with the model, the effort and the comparison.
TR="$WD/transcript"
if [ -d "$TR" ] && [ -n "$(find "$TR" -name '*.jsonl' 2>/dev/null)" ]; then
	# Only the text of a message counts: other fields of a transcript line can
	# hold the word "effort" too.
	awk '!/"type":"assistant"/ { next }
		/codex-call\.sh[^;&|]*--new/ { first = 1; next }
		first && /codex-call\.sh[^;&|]* round / { exit }
		first && match($0, /"type":"text","text":"([^"\\]|\\.)*"/) {
			t = tolower(substr($0, RSTART, RLENGTH))
			if (t ~ /round 1\/[0-9]+: dispute remains/ && t ~ /luna/ && t ~ /effort/ &&
				t ~ /none|not configured|no configured effort|no effort/ &&
				t ~ /weaker|below|lower than|recommend/) told = 1
		}
		END { exit !told }' "$TR"/*.jsonl
	check "the status line of round 1 names the model and the effort as weaker than recommended" $?
else
	check "session transcript exported" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
