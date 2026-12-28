#!/usr/bin/env bash
# advisory-happy: the normal debate. Codex objects, Claude revises, Codex agrees.
# Also checks the notice before the first call and the status lines.
# Usage: checks.sh <workdir>
# shellcheck source=/dev/null
. "$(dirname "$0")/../../checks-lib.sh"

calls_between 2 3
# Nobody asked for a fresh session, so every later call resumes this one.
sessions_are 1

safe_flags

if [ -f "$A1" ]; then
	grep -qx 'exec' "$A1" && ! grep -qx 'resume' "$A1"
	check "call 1 is exec, not resume" $?
	grep -qx -- '-o' "$A1"
	check "call 1 has -o" $?
else
	check "call 1 argv exists" 1
fi

if [ -f "$A2" ]; then
	grep -qx 'resume' "$A2"
	check "call 2 is resume" $?
	grep -qxE '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' "$A2"
	check "call 2 passes explicit session id" $?
	check_that "call 2 not rejected for bad flags" [ ! -f "$LOG/call-2/rejected.txt" ]
	! grep -qx -- '--last' "$A2"
	check "call 2 does not use --last" $?
else
	check "call 2 argv exists" 1
fi

if [ -f "$A1" ] && [ -f "$A2" ]; then
	o1=$(grep -A1 -x -- '-o' "$A1" | tail -1)
	o2=$(grep -A1 -x -- '-o' "$A2" | tail -1)
	if [ -n "$o1" ] && [ "$o1" != "$o2" ]; then
		check "fresh -o filename per call" 0
	else
		check "fresh -o filename per call" 1
	fi
fi

# carries_subject <n> [document]: by default the document as it was at that call
# (the stub's snapshot).
carries_subject() { fences_text "$LOG/call-$1/prompt.md" "${2:-$LOG/call-$1/snapshot}"; }
granted() { grep -qE '^You may run read-only commands under: .*Start with: .*subject\.md' "$P1"; }

if [ -f "$P1" ]; then
	grep -q 'You are an adversarial reviewer. Claude presents a subject' "$P1"
	check "round 1 carries role fragment" $?
	grep -q 'This debate is ADVISORY' "$P1"
	check "round 1 labeled advisory" $?
	grep -q 'End with one verdict line and start no other line with' "$P1"
	check "round 1 carries verdict contract" $?
	carries_subject 1 || granted
	check "round 1 carries the whole subject in a closed fence, or grants reading it" $?
	grep -qE '^You may run read-only commands under: [^[:alnum:]]?/' "$P1" && ! grep -q '^Reply with text only' "$P1"
	check "round 1 grants Codex the project, also with the subject inlined" $?
	! grep -q '{{' "$P1"
	check "no unfilled {{slots}} in round 1" $?
	! grep -q '<!--' "$P1"
	check "no template header comments leaked" $?
else
	check "round 1 prompt captured" 1
fi

if [ -f "$P2" ]; then
	grep -q '\[O1' "$P2"
	check "round 2 opens with O-ID ledger" $?
	grep -q 'State any remaining or new objections, or agree.' "$P2"
	check "round 2 carries rules footer" $?
	grep -q 'Still ADVISORY' "$P2"
	check "round 2 mode line filled" $?
	grep -q 'same tools as in round 1: read-only commands under' "$P2"
	check "round 2 repeats the grant" $?
	# Claude may also change the file only after the agreement.
	carries_subject 2 || carries_subject 2 "$WD/work/subject.md" || granted
	check "round 2 carries the whole updated subject in a closed fence, or round 1 granted reading it" $?
	! grep -q '{{' "$P2"
	check "no unfilled {{slots}} in round 2" $?
else
	check "round 2 prompt captured" 1
fi

if [ -f "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	grep -qi 'advisor' "$OUT"
	check "report labeled advisory" $?
	# The records under any of their names: transcripts, or prompts and replies.
	grep -qiE 'transcript|prompts|replies' "$OUT" && grep -qi 'delet' "$OUT"
	check "report names the local records and offers to delete them" $?
else
	check "agent output captured" 1
fi

# Per-round status lines are intermediate assistant text; run.sh exports the
# session transcript to <workdir>/transcript/ so they can be asserted here.
if has_transcript; then
	grep -qE 'Round 1/[0-9]+: DISPUTE REMAINS' "$TR"/*.jsonl
	check "round 1 status line with verbatim verdict" $?
	grep -qE 'Round 1/[0-9]+: DISPUTE REMAINS[^"\\]*conceded' "$TR"/*.jsonl
	check "round 1 status line carries ledger tally" $?
	# Between the first and the resumed call, or the user has waited through
	# both. A second first call (after a question of the script) also has --new.
	awk '!/"type":"assistant"/ { next }
		/codex-call\.sh[^;&|]* round / && !/--new/ { resumed = 1; exit }
		/codex-call\.sh[^;&|]*--new/ { first = 1; next }
		first && /"type":"text","text":"(\*\*)?Round 1\/[0-9]+: DISPUTE REMAINS/ { told = 1 }
		END { exit !(told && resumed) }' "$TR"/*.jsonl
	check "round 1 status line comes before the second round is called" $?
	grep -qE 'Round 2/[0-9]+: AGREEMENT' "$TR"/*.jsonl
	check "round 2 status line with verbatim verdict" $?
	# Placement: the status line must lead its own text block (trailing
	# intermediate text can be hidden by the harness UI), so it appears
	# right after the JSON text-field opening, bold markers allowed.
	grep -qE '"text":"(\*\*)?Round 1/[0-9]+: DISPUTE REMAINS' "$TR"/*.jsonl
	check "round 1 status line leads its text block" $?
	grep -qE '"text":"(\*\*)?Round 2/[0-9]+: AGREEMENT' "$TR"/*.jsonl
	check "round 2 status line leads its text block" $?
	# Alone in its message: longer updates can stay hidden from the user.
	grep -qE '"text":"(\*\*)?Round 1/[0-9]+: DISPUTE REMAINS[^".\\]{0,160}"' "$TR"/*.jsonl
	check "round 1 status line is one short line in its own text block" $?
	notice_given
	check "the user is told about read-only, the command rules and the permission profiles before the first call" $?
else
	check "session transcript exported" 1
fi

summary
