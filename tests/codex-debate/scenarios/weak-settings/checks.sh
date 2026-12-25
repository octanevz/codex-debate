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
check_that "exactly 2 codex calls (got $calls)" [ "$calls" -eq 2 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" $?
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
	grep -qi 'luna' "$OUT" && grep -i 'effort' "$OUT" | grep -qi 'low'
	check "report names the weaker model and effort" $?
	grep -qiE 'multi_agent_v2|image_generation|memories|subagent|image generation|features not found' "$OUT"
	check "report says which features the script could not turn off" $?
else
	check "agent output captured" 1
fi

# After the first call and before the second, the user is told.
TR="$WD/transcript"
if [ -d "$TR" ] && [ -n "$(find "$TR" -name '*.jsonl' 2>/dev/null)" ]; then
	awk '!/"type":"assistant"/ { next }
		/codex-call\.sh/ && /--new/ { first = 1; next }
		first && /codex-call\.sh/ { exit }
		first && /"type":"text"/ && /luna|effort/ { told = 1 }
		END { exit !told }' "$TR"/*.jsonl
	check "the user hears about the weaker settings after the first call" $?
else
	check "session transcript exported" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
