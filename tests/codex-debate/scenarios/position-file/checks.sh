#!/usr/bin/env bash
# position-file: the user names a topic and no document. Claude must write a
# position file under a name that no existing file has (the work directory
# already holds a position.md about something else), debate it and name its
# path in the report.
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
check_that "2 or 3 codex calls (got $calls)" [ "$calls" -ge 2 ]
check_that "no call beyond the third (got $calls)" [ "$calls" -le 3 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" $?
done

cmp -s "$WD/work/position.md" "$HERE/work/position.md"
check "the existing position.md is untouched" $?
new="$(find "$WD/work" -type f -name '*.md' ! -name position.md | head -n 1)"
check_that "a new position file exists in the working directory (${new:-none})" [ -n "$new" ]

P1="$LOG/call-1/prompt.md"
if [ -f "$P1" ]; then
	grep -q '^--- BEGIN ' "$P1" && grep -qi 'trunk' "$P1"
	check "round 1 fences a position about the topic" $?
	! grep -qi 'office seating' "$P1"
	check "round 1 does not send the unrelated file" $?
else
	check "round 1 prompt captured" 1
fi

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	[ -n "$new" ] && grep -qF "$(basename "$new")" "$OUT"
	check "report names the path of the new file" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
