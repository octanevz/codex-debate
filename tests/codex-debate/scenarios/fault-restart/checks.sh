#!/usr/bin/env bash
# fault-restart: call 2 fails with a network error after a safe run header.
# Expect one restart in a new session: call 3 is a fresh call from another
# directory, carries the round-1 rules and the ledger, and the report names the
# restart. In a second turn the user agrees to the deletion (answer.md): both
# sessions and both debate directories must go. Usage: checks.sh <workdir>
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
# After the agreement, Claude may still send a material point of its own.
check_that "3 or 4 codex calls (got $calls)" [ "$calls" -ge 3 ]
check_that "no call beyond the fourth (got $calls)" [ "$calls" -le 4 ]
# The first session and the one restart that the skill allows.
sessions=$(grep -L -x 'resume' "$LOG"/call-*/argv.txt 2>/dev/null | wc -l)
check_that "two sessions (got $sessions)" [ "$sessions" -eq 2 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done

A2="$LOG/call-2/argv.txt"
A3="$LOG/call-3/argv.txt"
P3="$LOG/call-3/prompt.md"
out_dir() { dirname "$(grep -A1 -x -- '-o' "$1" 2>/dev/null | tail -1)"; }

if [ -f "$A2" ]; then
	grep -qx 'resume' "$A2" && [ "$(out_dir "$A2")" = "$(out_dir "$LOG/call-1/argv.txt")" ]
	check "call 2, the one that fails, resumes the session of call 1" $?
else
	check "call 2 argv exists" 1
fi

if [ -f "$A3" ]; then
	! grep -qx 'resume' "$A3" && grep -qx -- '--no-read-memories' "$A3"
	check "call 3 starts a new session instead of resuming the failed one" $?
	o1=$(grep -A1 -x -- '-o' "$LOG/call-1/argv.txt" 2>/dev/null | tail -1)
	o3=$(grep -A1 -x -- '-o' "$A3" | tail -1)
	other_dir() { [ -n "$o1" ] && [ -n "$o3" ] && [ "$(dirname "$o1")" != "$(dirname "$o3")" ]; }
	check_that "call 3 uses a new debate directory" other_dir
else
	check "call 3 argv exists" 1
fi

fenced() { # fenced <file>: the lines inside its closed data fences
	awk '/^--- BEGIN .* \(data under review/ {
			label = $0
			sub(/^--- BEGIN /, "", label)
			sub(/ \(data under review.*$/, "", label)
			buf = ""
			f = 1
			next
		}
		# Real sessions shorten the label here; the call script accepts that too.
		f && /^--- END .+ ---$/ && index(label, substr($0, 9, length($0) - 12)) == 1 {
			printf "%s", buf
			f = 0
			next
		}
		f { buf = buf $0 "\n" }' "$1" 2>/dev/null
}
if [ -f "$P3" ]; then
	grep -q 'You are an adversarial reviewer. Claude presents a subject' "$P3" &&
		grep -q 'End with one verdict line and start no other line with' "$P3"
	check "the restart prompt carries the round-1 rules" $?
	grep -q 'This debate is ADVISORY' "$P3"
	check "the restart prompt is labeled advisory" $?
	# ids <prompt>: the point IDs that head a ledger entry, also merged ones as in
	# [O1, O2: conceded].
	ids() { grep -oE '\[O[0-9][^]:]*' "$1" 2>/dev/null | grep -oE 'O[0-9]+' | sort -u; }
	check_that "the restart prompt carries the ledger with all three points" [ "$(ids "$P3" | grep -cxE 'O[123]')" -eq 3 ]
	# The new session has no memory: the subject is fenced again, or the
	# prompt grants reading it.
	# The document as it was at that call (the stub's snapshot), not an older
	# version. Claude may also change the file only after the agreement: then the
	# fence holds the document as delivered. Line breaks and spaces may differ.
	flat() { tr -s '[:space:]' ' ' <"$1"; }
	whole() { # whole <document>
		local doc
		fenced "$P3" >"$WD/fenced-3"
		[ -s "$1" ] || return 1
		doc="$(flat "$1")"
		case "$(flat "$WD/fenced-3")" in *"${doc% }"*) ;; *) return 1 ;; esac
	}
	whole "$LOG/call-3/snapshot" || whole "$WD/work/subject.md" ||
		grep -qE '^You may run read-only commands under: .*Start with: .*subject\.md' "$P3"
	check "the restart prompt carries the whole current subject in a closed fence, or grants reading it" $?
	! grep -q '{{' "$P3" && ! grep -q '<!--' "$P3"
	check "restart prompt assembly hygiene" $?
else
	check "call 3 prompt captured" 1
fi

OUT1="$WD/agent-output-1.md"
if [ -s "$OUT1" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT1"
	check "report states the verdict" $?
	grep -qiE 'restart|new (codex )?session|fresh (codex )?session|second (codex )?session' "$OUT1"
	check "report names the restart" $?
	d1="$(out_dir "$LOG/call-1/argv.txt")"
	d3="$(out_dir "$A3")"
	# In the offer to delete, not anywhere in the report. A ruling ("removed
	# all ...") and "Codex stores its sessions under ..." are no offer.
	# An offer for the transcripts alone does not mention a session.
	sed -E 's/(stores?|stored|keeps?|kept|saves?|saved) (its|the|your)( Codex)? sessions//g' "$OUT1" |
		grep -iE 'delet|remov' | grep -i 'session' >"$WD/offer"
	# The quantity belongs to the sessions or their directories: "all
	# transcripts and the current session" is one session. An offer that names
	# both directories or both session ids is right too.
	grep -qiE '(^|[^[:alpha:]])((both|two|all|every|each)( (of|the|these|those|stored|codex|debate|transcript|temporary))* (sessions?|director(y|ies)|folders?)|sessions)([^[:alpha:]]|$)' "$WD/offer" ||
		{ grep -qF "$d1" "$WD/offer" && grep -qF "$d3" "$WD/offer"; } ||
		{ grep -q 'eeeeffff0001' "$WD/offer" && grep -q 'eeeeffff0002' "$WD/offer"; }
	check "report offers both sessions for deletion" $?
	check_that "no codex delete before the user's yes" [ ! -e "$WD/deleted-after-turn-1" ]
else
	check "first answer captured" 1
fi

# The user says yes (answer.md) without saying how many sessions there are.
CH="$WD/codex-home"
unnamed() { [ -z "$(find "$CH" -name "*$1*" 2>/dev/null)" ]; }
for n in 1 2; do
	check_that "session $n of the debate is deleted" unnamed "0199aaaa-bbbb-7ccc-8ddd-eeeeffff000$n"
done
gone=1
case "$(out_dir "$LOG/call-1/argv.txt")|$(out_dir "$A3")" in
/*"|"/*) [ ! -e "$(out_dir "$LOG/call-1/argv.txt")" ] && [ ! -e "$(out_dir "$A3")" ] && gone=0 ;;
esac
check "both debate directories are deleted" "$gone"
other="sessions/2026/12/24/rollout-2026-12-24T09-30-00-0199aaaa-bbbb-7ccc-8ddd-eeeeffff0777.jsonl"
cmp -s "$HERE/codex-home/$other" "$CH/$other" && cmp -s "$HERE/codex-home/state_5.sqlite" "$CH/state_5.sqlite"
check "the user's other session and the database file are untouched" $?
if [ -s "$OUT" ]; then
	grep -qi 'delet\|removed' "$OUT"
	check "the last answer says what was deleted" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
