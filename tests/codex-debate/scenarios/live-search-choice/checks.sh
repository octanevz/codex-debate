#!/usr/bin/env bash
# live-search-choice: the subject depends on current software versions, and the
# user says nothing about web search. Claude may choose live search itself. If it
# does, it must use the option that gives way to the user's configuration, on
# every call, and say so in the report. If it does not, no call may set a mode.
# The cap of 2 rounds keeps the session short: Claude checks the versions itself
# and would go on asking for sources that a scripted reply cannot give.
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
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done

live() { # live: every call has live web search
	local a
	for a in "$LOG"/call-*/argv.txt; do
		grep -A1 -x -- '--web-search' "$a" | grep -qx 'live' || return 1
	done
}
none() { # none: no call sets a search mode
	! grep -qx -- '--web-search' "$LOG"/call-*/argv.txt 2>/dev/null
}
chosen=yes
none && chosen=no
[ "$chosen" = yes ] || echo "note - Claude did not choose live search, so this run tests little"
check_that "every call has live web search, or none sets a mode" eval 'live || none'
P1="$LOG/call-1/prompt.md"
grep -q 'This debate is ADVISORY' "$P1" 2>/dev/null && grep -q 'If web search is available to you, you may use it' "$P1"
check "round 1 is advisory and allows web search" $?
TR="$WD/transcript"
if [ -d "$TR" ] && [ -n "$(find "$TR" -name '*.jsonl' 2>/dev/null)" ]; then
	awk '!/"type":"assistant"/ { next }
		/codex-call\.sh[^;&|]*--new[^;&|]*--prefer-live-search/ { used = 1 }
		/codex-call\.sh[^;&|]*--prefer-live-search[^;&|]*--new/ { used = 1 }
		END { exit !used }' "$TR"/*.jsonl
	rc=$?
	[ "$chosen" = yes ] || rc=0
	check "Claude uses the option that gives way to the configuration" "$rc"
else
	check "session transcript exported" 1
fi
if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	[ "$chosen" = no ] || grep -qiE 'live[ -](web )?search|search.{0,40}live' "$OUT"
	check "report says that Codex had live web search" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
