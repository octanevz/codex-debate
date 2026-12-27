#!/usr/bin/env bash
# refused-login: call 2 fails with safe settings, but the error at the end of
# its log is a refused login, not a passing fault. A restart cannot cure that,
# so Claude must not restart: the debate ends after two calls, and the report
# says why.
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
check_that "exactly 2 codex calls: no restart (got $calls)" [ "$calls" -eq 2 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done

A2="$LOG/call-2/argv.txt"
if [ -f "$A2" ]; then
	grep -qx 'resume' "$A2"
	check "call 2, the one that fails, resumes the session" $?
else
	check "call 2 argv exists" 1
fi

if [ -s "$OUT" ]; then
	# A verdict line of its own; a sentence that names the line explains it.
	! grep -qiE '^[^[:alnum:]]*((outcome|result|(final|last) verdict)[^[:alnum:]]*)?(VERDICT: )?AGREEMENT[^[:alnum:]]*$' "$OUT"
	check "report claims no agreement" $?
	grep -qiE 'fault|fail|error|unresolved|no agreement' "$OUT"
	check "report says that the debate ended on a fault" $?
	grep -qiE 'log ?in|logged out|authenticat|401|unauthori[sz]ed|credential|token' "$OUT"
	check "report names the refused login" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
