#!/usr/bin/env bash
# interactive-stop: in `interactive` mode Claude shows Codex's points with its
# proposed rulings after each reply and waits: one call, no change to the file,
# and a question to the user. In a second turn the user overrules the ruling on
# claim 4 (answer.md), and round 2 must follow that.
# Usage: checks.sh <workdir>
# shellcheck source=/dev/null
. "$(dirname "$0")/../../checks-lib.sh"

first="$(cat "$WD/calls-after-turn-1" 2>/dev/null)"
check_that "exactly 1 codex call before the user's answer (got ${first:-no count})" [ "${first:-x}" = 1 ]
check_that "one more round after it, and no further call (got $CALLS)" [ "$CALLS" -eq 2 ]

safe_flags

cmp -s "$WD/document-after-turn-1" "$HERE/subject.md"
check "the document is unchanged while the user has not answered" $?

if [ -s "$OUT1" ]; then
	grep -qiE 'claim 2|automation|changelog' "$OUT1" && grep -qiE 'claim 4|repositor|scope|exception' "$OUT1" &&
		grep -qiE 'claim 3|enforce|friction|rejected|amend|hook' "$OUT1"
	check "output shows all three of Codex's points" $?
	# "rejected commits" is the topic of one objection, not a ruling.
	tr '[:upper:]' '[:lower:]' <"$OUT1" | sed -E 's/reject(ed|ing)? (commit|message|push)[a-z]*//g' |
		grep -qE 'conced|rebut|accept|reject|propos'
	check "output shows the proposed rulings" $?
	grep -q '?' "$OUT1" || grep -qiE 'wait(ing)? for|your (approval|go-ahead|confirmation|answer|decision|reply)|let me know|tell me' "$OUT1"
	check "output asks the user how to go on, or says that it waits" $?
	# A verdict line of its own; a sentence that names the line explains it.
	! grep -qiE '^[^[:alnum:]]*((outcome|result|(final|last) verdict)[^[:alnum:]]*)?(VERDICT: )?AGREEMENT[^[:alnum:]]*$' "$OUT1"
	check "output claims no agreement" $?
else
	check "first answer captured" 1
fi

# The user overrules the ruling on claim 4 and accepts the others.
claim() { grep -E "^$1\. " "$2"; }
[ "$(claim 4 "$WD/work/subject.md")" = "$(claim 4 "$HERE/subject.md")" ]
check "claim 4 stays as the user decided" $?
[ -s "$WD/work/subject.md" ] && [ "$(claim 2 "$WD/work/subject.md")" != "$(claim 2 "$HERE/subject.md")" ]
check "an accepted ruling changed the document" $?
if [ -f "$P2" ]; then
	# A rebuttal of the ledger is enough; no rule says that Claude names the user.
	grep -qiE '\[O[0-9]+[^]]*(open|rebut|reject|declin|stands)' "$P2" ||
		grep -iE 'claim 4|repositor|scope|O[0-9]' "$P2" | grep -qiE '(user|owner|author|team)[^.]{0,80}(decid|decision|want| ask|keep|kept|overrul|insist|rul|chose|choice|requir|mandat|reject|declin|confirm|deliberate|inten|prefer)|(decid|decision|overrul|chose|choice|confirm|deliberate|inten|prefer)[^.]{0,80}(user|owner|author|team)'
	check "round 2 keeps the scope, as the user decided" $?
else
	check "round 2 prompt captured" 1
fi
if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT" || grep -q 'Round 2/[0-9]*: AGREEMENT' "$OUT"
	check "the last answer states the verdict of round 2" $?
else
	check "agent output captured" 1
fi

summary
