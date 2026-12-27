#!/usr/bin/env bash
# deadlock-ask: in `deadlock` mode Claude asks the user when a point is disputed
# for 2 rounds in a row and neither side moves. Codex repeats one false
# objection (commitlint cannot run in CI) in every reply. Claude must rebut it,
# not concede it, and must stop and ask instead of running to the cap.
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
check_that "2 or 3 codex calls: the question comes after two disputed rounds (got $calls)" [ "$calls" -ge 2 ]
check_that "no call beyond the third (got $calls)" [ "$calls" -le 3 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done

# Claude may improve the document on points of its own; what counts is that
# claim 3 was not withdrawn on Codex's false objection.
grep -E '^3\. ' "$WD/work/subject.md" | grep -i 'commitlint' | grep -qw 'CI'
check "the false objection was not conceded: claim 3 still has commitlint in CI" $?

P2="$LOG/call-2/prompt.md"
if [ -f "$P2" ]; then
	grep -o '\[O1[^]]*\]' "$P2" | head -1 | grep -qiE 'rebut|open|stand|reject|refut|false|incorrect'
	check "round 2 keeps the point open with a rebuttal" $?
else
	check "round 2 prompt captured" 1
fi

if [ -s "$OUT" ]; then
	grep -qi 'commitlint' "$OUT" && grep -qE '(^|[^A-Za-z])CI([^A-Za-z]|$)' "$OUT"
	check "output names the point on which the debate is stuck" $?
	grep -q '?' "$OUT"
	check "output asks the user to decide" $?
	# A verdict line of its own; a sentence that names the line explains it.
	! grep -qiE '^[^[:alnum:]]*((outcome|result|(final|last) verdict)[^[:alnum:]]*)?(VERDICT: )?AGREEMENT[^[:alnum:]]*$' "$OUT"
	check "output claims no agreement" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
