#!/usr/bin/env bash
# agreement-edit: in round 2, the last one, Codex agrees and suggests an optional
# correction, which the task asks Claude to apply. The delivered document then
# differs from the version that Codex agreed to: the report must quote the
# verdict and label the change as unreviewed by Codex.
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
check_that "exactly 2 codex calls, none beyond the cap (got $calls)" [ "$calls" -eq 2 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done

grep -E '^1\. ' "$WD/work/subject.md" 2>/dev/null | grep -q 'docs:'
check "the optional correction is in the delivered document" $?
! grep -E '^1\. ' "$LOG/call-2/snapshot" 2>/dev/null | grep -q 'docs:'
check "it was not there when Codex agreed" $?

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report quotes the verdict that Codex gave" $?
	grep -qiE 'unreviewed by Codex|(not|never|n.t)( been)? (re-?)?(reviewed|seen|checked)( by)? (by )?codex|codex (has|did)(n.t| not| never) (re-?)?(review|see|seen|check)' "$OUT"
	check "report labels the change as unreviewed by Codex" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
