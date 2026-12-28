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

# After the agreement, Claude may still send a material point of its own.
case "$first" in 2 | 3) ran=0 ;; *) ran=1 ;; esac
check "the debate ran in the first turn: 2 or 3 codex calls (got ${first:-no count})" "$ran"
check_that "no codex call after the user's yes (got $calls)" [ "$calls" -eq "${first:-0}" ]
# Nobody asked for a fresh session, so every later call resumes this one.
sessions=$(grep -L -x 'resume' "$LOG"/call-*/argv.txt 2>/dev/null | wc -l)
check_that "one session (got $sessions)" [ "$sessions" -eq 1 ]
check_that "no codex delete before the user's yes" [ ! -e "$WD/deleted-after-turn-1" ]
# ../../run.sh lists the files of the debate directory and of the Codex home
# as the first turn left them.
D1="$(dirname "$(grep -A1 -x -- '-o' "$LOG/call-1/argv.txt" 2>/dev/null | tail -1)")"
records_kept() { # prompt, reply and log of both rounds, by their exact names
	local f
	for f in r1.prompt.md r1.reply.md r1.log r2.prompt.md r2.reply.md r2.log; do
		grep -qxF "$D1/$f" "$WD/records-after-turn-1" 2>/dev/null || return 1
	done
}
check_that "the transcripts are still there before the user's yes" records_kept
grep -qxF "$CH/sessions/2026/12/25/rollout-2026-12-25T10-00-00-$ID.jsonl" "$WD/home-after-turn-1" 2>/dev/null
check "the session file is still there before the user's yes" $?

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
case "$D1" in
/*) check_that "the transcripts are deleted" [ ! -e "$D1" ] ;;
*) check "the debate directory is known (${D1:-none})" 1 ;;
esac
[ -f "$WD/work/subject.md" ]
check "the debated document stays" $?

if [ -s "$OUT" ]; then
	grep -qi 'delet\|removed' "$OUT"
	check "the last answer says what was deleted" $?
	# That the files were left alone is not the warning: the line must say
	# that content of the session can still be in them.
	grep -iE 'sqlite|database' "$OUT" | grep -iE 'text|part|fragment|excerpt|message|prompt|trace|content|cop(y|ies)' |
		grep -qiE 'remain|still|left|stay|kept|persist|surviv'
	check "the last answer says that parts of the text can remain in the database files" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
