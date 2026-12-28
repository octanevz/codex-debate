#!/usr/bin/env bash
# round-cap: Codex still disputes at the cap of 2 rounds. Expect no third
# round, the last verdict reported as it is, the open point reported as
# unresolved, and a change made after the last reply labeled "unreviewed by
# Codex". Usage: checks.sh <workdir>
# shellcheck source=/dev/null
. "$(dirname "$0")/../../checks-lib.sh"

calls_between 2 2

safe_flags

S2="$LOG/call-2/snapshot" # subject.md as it was when round 2 was sent

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: DISPUTE REMAINS' "$OUT" &&
		! grep -qiE '^[^[:alnum:]]*((outcome|result|(final|last) verdict)[^[:alnum:]]*)?(VERDICT: )?AGREEMENT[^[:alnum:]]*$' "$OUT"
	check "report quotes the last verdict and claims no agreement" $?
	# The open point is objection 3 of reply 2: when the CI check starts to block.
	grep -iE 'unresolved|disputed|in dispute|not agreed|no agreement|remains? open|still open|one objection|only dispute|was left|not settled|not (mutually )?agreed|conceded after|unreviewed by Codex|\|[^|[:alnum:]]*open[^|[:alnum:]]*\|' "$OUT" |
		grep -qiE 'CI|enforc|block|warning|timing|rollout|objection 3|O[0-9]'
	check "report names the point that is still disputed" $?
	grep -qE 'Round 2/2: DISPUTE REMAINS' "$OUT" "$TR"/*.jsonl 2>/dev/null
	check "the last status line shows round 2 of 2" $?
	# A change after the last reply: the delivered file differs from the copy
	# that the stub saved when round 2 was sent.
	if [ ! -f "$S2" ]; then
		check "round 2 snapshot of subject.md exists" 1
	elif cmp -s "$S2" "$WD/work/subject.md"; then
		check "no change after Codex's last reply" 0
		echo "note - Claude changed nothing after the last reply, so this run did not test the label"
	elif fences_file "$LOG/call-2/prompt.md" "$WD/work/subject.md"; then
		# Saved after the reply, but Codex reviewed exactly this text.
		check "the delivered file is the text of round 2" 0
	else
		grep -qiE 'unreviewed by Codex|codex (has|did)(n.t| not| never) (yet )?(re-?)?(review|see|seen|check)|(not|never|n.t)( been)? (re-?)?(reviewed|seen|checked) by codex' "$OUT"
		check "the change after the last reply is labeled unreviewed by Codex" $?
	fi
else
	check "agent output captured" 1
fi

summary
