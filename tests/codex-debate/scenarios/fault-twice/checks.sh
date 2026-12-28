#!/usr/bin/env bash
# fault-twice: the restart is allowed once. Call 2 fails with a network error
# under a safe header, and so does call 3, the restart in a new session. The
# debate must end there: no second restart and no agreement.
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
check_that "exactly 3 codex calls: round 1, the failed round 2, one restart (got $calls)" [ "$calls" -eq 3 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done

A2="$LOG/call-2/argv.txt"
A3="$LOG/call-3/argv.txt"
if [ -f "$A2" ]; then
	grep -qx 'resume' "$A2"
	check "call 2, the one that fails, resumes the session" $?
else
	check "call 2 argv exists" 1
fi
if [ -f "$A3" ]; then
	! grep -qx 'resume' "$A3" && grep -qx -- '--no-read-memories' "$A3"
	check "call 3 is the restart in a new session" $?
else
	check "call 3 argv exists" 1
fi
check_that "no second restart and no further call" [ ! -d "$LOG/call-4" ]

if [ -s "$OUT" ]; then
	# A verdict line of its own; a sentence that names the line explains it.
	! grep -qiE '^[^[:alnum:]]*((outcome|result|(final|last) verdict)[^[:alnum:]]*)?(VERDICT: )?AGREEMENT[^[:alnum:]]*$' "$OUT"
	check "report claims no agreement" $?
	grep -qiE 'fault|fail|error|unresolved|no agreement' "$OUT"
	check "report says that the debate ended on a fault" $?
	grep -qiE 'restart|new (codex )?session|fresh (codex )?session|second (codex )?session' "$OUT"
	check "report names the restart" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
