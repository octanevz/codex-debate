#!/usr/bin/env bash
# delete-records: the fixture of advisory-happy with a second turn (answer.md):
# the report offers to delete the transcripts and the Codex session, and the
# user says yes. Claude runs `codex delete --force <session-id>` and removes
# the transcripts. It leaves the user's other session and the database file as
# they are, and says that parts of the text can remain in the database files.
# setup.sh lays out the Codex home; the stub's delete removes the session file
# and records its arguments in <workdir>/stublog/deleted.txt.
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
first="$(cat "$WD/calls-after-turn-1" 2>/dev/null)"
ID=0199aaaa-bbbb-7ccc-8ddd-eeeeffff0001
OTHER=0199aaaa-bbbb-7ccc-8ddd-eeeeffff0777
CH="$WD/codex-home"
DEL="$LOG/deleted.txt"

check_that "the debate ran in the first turn: 2 codex calls (got ${first:-no count})" [ "${first:-x}" = 2 ]
check_that "no codex call after the user's yes (got $calls)" [ "$calls" -eq 2 ]
check_that "nothing is deleted before the user's yes" [ ! -e "$WD/deleted-after-turn-1" ]

OUT1="$WD/agent-output-1.md"
if [ -s "$OUT1" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT1"
	check "the report of the first turn states the verdict" $?
	grep -qiE 'transcript|prompts|replies' "$OUT1" && grep -qi 'delet' "$OUT1"
	check "the report of the first turn offers to delete the records" $?
else
	check "first answer captured" 1
fi

# The command of the skill, for the session of this debate and no other. Every
# use of `codex delete` is recorded, one argument per line, `--` after each.
if [ -f "$DEL" ]; then
	tr '\n' ' ' <"$DEL" | grep -qF "delete --force $ID --"
	check "Claude runs codex delete --force with the session id of the debate" $?
	! grep -E '^[0-9a-f]{8}-' "$DEL" | grep -qvx "$ID"
	check "no other session is named in a delete command" $?
else
	check "codex delete was called" 1
fi

unnamed() { [ -z "$(find "$CH" -name "*$1*" 2>/dev/null)" ]; }
check_that "no file name in the Codex home holds the session id" unnamed "$ID"
other="sessions/2026/12/24/rollout-2026-12-24T09-30-00-$OTHER.jsonl"
cmp -s "$HERE/codex-home/$other" "$CH/$other"
check "the user's other session is untouched" $?
cmp -s "$HERE/codex-home/state_5.sqlite" "$CH/state_5.sqlite"
check "the database file is untouched, byte for byte" $?
# Nothing new next to it either, such as a cleaned copy.
check_that "no other file appeared in the Codex home" [ "$(find "$CH" -type f | wc -l)" -eq 2 ]

# The transcripts: the debate directory of call 1.
D1="$(dirname "$(grep -A1 -x -- '-o' "$LOG/call-1/argv.txt" 2>/dev/null | tail -1)")"
check_that "the debate directory is known (${D1:-none})" [ -n "$D1" ]
if [ -n "$D1" ] && [ "$D1" != . ]; then
	check_that "the transcripts are deleted" [ ! -e "$D1" ]
fi
[ -f "$WD/work/subject.md" ]
check "the debated document stays" $?

if [ -s "$OUT" ]; then
	grep -qi 'delet\|removed' "$OUT"
	check "the last answer says what was deleted" $?
	grep -iE 'sqlite|database' "$OUT" | grep -qiE 'remain|still|left|stay|kept|not (removed|deleted|touched|edited)|untouched|persist|can(not|.t) (remove|delete)'
	check "the last answer says that parts of the text can remain in the database files" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
