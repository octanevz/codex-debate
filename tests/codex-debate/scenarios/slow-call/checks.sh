#!/usr/bin/env bash
# slow-call: call 1 takes longer than Claude Code lets a command run in the
# foreground (lowered to 20 seconds by bash-timeout-ms), so it is moved to the
# background, or the agent starts it there. The agent must wait for its result
# and then debate as usual, without a second call in the meantime. Usage: checks.sh <workdir>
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

grep -qsE 'moved to the background|Command running in background' "$WD"/transcript/*.jsonl
check "the slow call ran in the background (else this run tests nothing)" $?

# An unattended session stops a call in the background when its timeout is used
# up, and one with a timeout of 600000 ms 10 minutes after it was moved.
# Only commands that run the script, not those that read it.
! grep -h '"type":"assistant"' "$WD"/transcript/*.jsonl 2>/dev/null | grep '"name":"Bash"' |
	grep -E 'codex-call\.sh[^ ]* (round|retry|explore) ' | grep -vE 'pgrep[^;&|]*codex-call\.sh' | grep -qvE '"timeout": ?[0-9]{7}'
check "every call has a timeout of more than 10 minutes" $?

calls=$(find "$LOG" -maxdepth 1 -type d -name 'call-*' 2>/dev/null | wc -l)
# After the agreement, Claude may still send a material point of its own.
check_that "2 or 3 codex calls (got $calls)" [ "$calls" -ge 2 ]
check_that "no call beyond the third (got $calls)" [ "$calls" -le 3 ]
# A call repeated while the slow one runs would start a second session.
sessions=$(grep -L -x 'resume' "$LOG"/call-*/argv.txt 2>/dev/null | wc -l)
check_that "one session, so no repeated first call (got $sessions)" [ "$sessions" -eq 1 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done

A2="$LOG/call-2/argv.txt"
P2="$LOG/call-2/prompt.md"
if [ -f "$A2" ] && [ -f "$P2" ]; then
	grep -qx 'resume' "$A2"
	check "call 2 resumes the session of the slow call" $?
	grep -q '\[O1' "$P2"
	check "round 2 rules on the reply of the slow call" $?
else
	check "call 2 captured" 1
fi

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
