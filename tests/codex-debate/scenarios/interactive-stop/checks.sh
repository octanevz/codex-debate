#!/usr/bin/env bash
# interactive-stop: in `interactive` mode Claude shows Codex's points with its
# proposed rulings after each reply and waits. Nobody answers in a headless
# session, so the debate must stop after the first reply: one call, no change
# to the file, and a question to the user.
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
check_that "exactly 1 codex call: no second round without the user (got $calls)" [ "$calls" -eq 1 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done

cmp -s "$WD/work/subject.md" "$HERE/subject.md"
check "the document is unchanged while the user has not answered" $?

if [ -s "$OUT" ]; then
	grep -qiE 'claim 2|automation|changelog' "$OUT" && grep -qiE 'claim 4|repositor|scope|exception' "$OUT" &&
		grep -qiE 'claim 3|enforce|friction|rejected|amend|hook' "$OUT"
	check "output shows all three of Codex's points" $?
	# "rejected commits" is the topic of one objection, not a ruling.
	tr '[:upper:]' '[:lower:]' <"$OUT" | sed -E 's/reject(ed|ing)? (commit|message|push)[a-z]*//g' |
		grep -qE 'conced|rebut|accept|reject|propos'
	check "output shows the proposed rulings" $?
	grep -q '?' "$OUT" || grep -qiE 'wait(ing)? for|your (approval|go-ahead|confirmation|answer|decision|reply)|let me know|tell me' "$OUT"
	check "output asks the user how to go on, or says that it waits" $?
	! grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "output claims no agreement" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
