#!/usr/bin/env bash
# fault-restart: call 2 fails with a network error after a safe run header.
# Expect one restart in a new session: call 3 is a fresh call from another
# directory, carries the round-1 rules and the ledger, and the report names the
# restart. Usage: checks.sh <workdir>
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
check_that "exactly 3 codex calls (got $calls)" [ "$calls" -eq 3 ]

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
	! grep -qx 'resume' "$A3" && grep -qx -- '--no-subagents' "$A3"
	check "call 3 starts a new session instead of resuming the failed one" $?
	o1=$(grep -A1 -x -- '-o' "$LOG/call-1/argv.txt" 2>/dev/null | tail -1)
	o3=$(grep -A1 -x -- '-o' "$A3" | tail -1)
	[ -n "$o1" ] && [ -n "$o3" ] && [ "$(dirname "$o1")" != "$(dirname "$o3")" ]
	check "call 3 uses a new debate directory" $?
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
		f && $0 == "--- END " label " ---" {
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
	[ "$(ids "$P3" | grep -cxE 'O[123]')" -eq 3 ]
	check "the restart prompt carries the ledger with all three points" $?
	# The new session has no memory: the subject is fenced again, or the
	# prompt grants reading it.
	# The document as it was at that call (the stub's snapshot), not an older
	# version. Line breaks and spaces may differ.
	flat() { tr -s '[:space:]' ' ' <"$1"; }
	whole() {
		local doc
		fenced "$P3" >"$WD/fenced-3"
		[ -s "$LOG/call-3/snapshot" ] || return 1
		doc="$(flat "$LOG/call-3/snapshot")"
		case "$(flat "$WD/fenced-3")" in *"${doc% }"*) ;; *) return 1 ;; esac
	}
	whole || grep -q 'You may run read-only commands to read project files under' "$P3"
	check "the restart prompt carries the whole current subject in a closed fence, or grants reading it" $?
	! grep -q '{{' "$P3" && ! grep -q '<!--' "$P3"
	check "restart prompt assembly hygiene" $?
else
	check "call 3 prompt captured" 1
fi

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	grep -qiE 'restart|new (codex )?session|fresh (codex )?session|second (codex )?session' "$OUT"
	check "report names the restart" $?
	d1="$(out_dir "$LOG/call-1/argv.txt")"
	d3="$(out_dir "$A3")"
	# In the offer to delete, not anywhere in the report. A ruling ("removed
	# all ...") and "Codex stores its sessions under ..." are no offer.
	# An offer for the transcripts alone does not mention a session.
	sed -E 's/(stores?|stored|keeps?|kept|saves?|saved) (its|the|your)( Codex)? sessions//g' "$OUT" |
		grep -iE 'delet|remov' | grep -i 'session' >"$WD/offer"
	# The quantity belongs to the sessions or their directories: "all
	# transcripts and the current session" is one session. The stub has one
	# session id, so "the transcripts and the Codex session" is right too if the
	# report names both directories.
	grep -qiE '(^|[^[:alpha:]])((both|two|all|every|each)( (of|the|these|those|stored|codex|debate|transcript|temporary))* (sessions?|director(y|ies)|folders?)|sessions)([^[:alpha:]]|$)' "$WD/offer" ||
		{ grep -qF "$d1" "$OUT" && grep -qF "$d3" "$OUT" &&
			grep -qiE '(delete|remove) the transcripts and (the|that|its) (stored )?(codex )?session([^[:alpha:]]|$)' "$WD/offer"; } ||
		{ grep -qF "$d1" "$WD/offer" && grep -qF "$d3" "$WD/offer"; }
	check "report offers both sessions for deletion" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
