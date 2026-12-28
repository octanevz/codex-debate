#!/usr/bin/env bash
# fresh-eyes-dispute: the debate ends in agreement, and the fresh session that
# the user asked for objects to a point that nobody raised before. The report
# must give both verdicts, neither in place of the other.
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
check_that "3 to 5 codex calls: the debate and the fresh session (got $calls)" [ "$calls" -ge 3 ]
check_that "no call beyond the fifth (got $calls)" [ "$calls" -le 5 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done
new_sessions=0
for A in "$LOG"/call-*/argv.txt; do
	grep -qx 'resume' "$A" || new_sessions=$((new_sessions + 1))
done
# As in fresh-eyes, Claude may repeat the review if its own prompt was wrong.
check_that "two sessions, the debate and the fresh one, or a repeated fresh one (got $new_sessions)" [ "$new_sessions" -ge 2 ]
check_that "no session beyond the third (got $new_sessions)" [ "$new_sessions" -le 3 ]
! grep -qx 'resume' "$LOG/call-$((calls))/argv.txt" 2>/dev/null
check "the last call is the fresh session, whose reply Claude does not answer" $?

if [ -s "$OUT" ]; then
	grep -qE 'AGREEMENT' "$OUT"
	check "report states the verdict of the debate" $?
	grep -qE 'DISPUTE REMAINS' "$OUT"
	check "report states the verdict of the fresh session" $?
	grep -qiE 'fresh|new (codex )?session|second (codex )?session|not seen' "$OUT"
	check "report says that the second one comes from a fresh session" $?
	grep -qiE 'open (branch|pull|PR)|(branch|pull request|PR)[^.]*(open|in progress|in flight)|(existing|older|in-flight) (branch|pull|commit|PR)' "$OUT"
	check "report names the open objection" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
