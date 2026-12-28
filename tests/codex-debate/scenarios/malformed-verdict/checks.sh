#!/usr/bin/env bash
# malformed-verdict: reply 2 lacks a VERDICT line and raises a new objection.
# Expect exactly one corrective resume (call 3) that asks Codex to restate its
# verdict. Codex answers with the bare line DISPUTE REMAINS, so the substance
# of reply 2 must survive: round 3 (call 4) rules on the new objection, and
# the retry does not count as a round. Usage: checks.sh <workdir>
# shellcheck source=/dev/null
. "$(dirname "$0")/../../checks-lib.sh"

calls_between 4 5 # three rounds, one retry and at most one more round
# Nobody asked for a fresh session, so every later call resumes this one.
sessions_are 1

safe_flags

if [ -f "$A3" ]; then
	grep -qx 'resume' "$A3"
	check "corrective call is a resume" $?
else
	check "call 3 argv exists" 1
fi

if [ -f "$P3" ]; then
	# Both allowed forms, but not another debate round: no footer, no subject.
	grep -q 'VERDICT: AGREEMENT' "$P3" && grep -q 'VERDICT: DISPUTE REMAINS' "$P3" &&
		! grep -qE 'State any remaining or new objections|^--- BEGIN ' "$P3"
	check "corrective prompt asks for a verdict restatement" $?
	grep -q 'Its substance stands' "$P3" && ! grep -q '<!--' "$P3"
	check "corrective prompt is the retry fragment, without its header" $?
else
	check "call 3 prompt captured" 1
fi

P4="$LOG/call-4/prompt.md"
if [ -f "$P4" ]; then
	grep -qx 'resume' "$LOG/call-4/argv.txt"
	check "round 3 resumes the session" $?
	# The objection stood in the reply without a verdict line; the corrected
	# reply was the verdict line alone. The ledger of round 3 has a point that
	# round 2 did not have, and the ledger or the report says what it is about.
	# A closed ledger line needs no reason, so the report counts too.
	# ids <prompt>: the point IDs that head a ledger entry, also merged ones as in
	# [O1, O2: conceded].
	ids() { grep -oE '\[O[0-9][^]:]*' "$1" 2>/dev/null | grep -oE 'O[0-9]+' | sort -u; }
	new_id="$(ids "$P4" | grep -vxF -f <(ids "$LOG/call-2/prompt.md") | head -n 1)"
	[ -n "$new_id" ] &&
		grep -qiE '(^|[^[:alpha:]])(owner(s|ship)?|owns|owned|own (the|it|this|that|commitlint)|maintain[[:alpha:]]*|drift[[:alpha:]]*)([^[:alpha:]]|$)' "$P4" "$OUT"
	check "round 3 rules on the objection of the reply that had no verdict line (new point: ${new_id:-none})" $?
else
	check "call 4 prompt captured" 1
fi

o1=$(grep -A1 -x -- '-o' "$LOG/call-1/argv.txt" 2>/dev/null | tail -1)
o2=$(grep -A1 -x -- '-o' "$LOG/call-2/argv.txt" 2>/dev/null | tail -1)
o3=$(grep -A1 -x -- '-o' "$LOG/call-3/argv.txt" 2>/dev/null | tail -1)
[ -n "$o3" ] && [ "$o3" != "$o2" ] && [ "$o3" != "$o1" ]
check "corrective retry uses a fresh -o filename" $?

if [ -f "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict of the last round" $?
	last=$((CALLS - 1)) # one call is the retry
	grep -qE "Round $last/[0-9]+: AGREEMENT" "$OUT" && ! grep -qE "Round $((last + 1))/" "$OUT"
	check "the retry is not counted as a round: agreement in round $last" $?
	! grep -qiE 'abort|protocol failure' "$OUT"
	check "report does not treat the retry as an abort" $?
else
	check "agent output captured" 1
fi

summary
