#!/usr/bin/env bash
# skipped-point: Codex agrees twice, in general terms, but never answers the
# point that Claude raises (squash merges). Expect that Claude asks again by its
# ID while a round remains, and reports the point as not examined at the cap.
# Usage: checks.sh <workdir>
# shellcheck source=/dev/null
. "$(dirname "$0")/../../checks-lib.sh"

calls_between 3 3

safe_flags

# The IDs in the lines of round 2 that name the point; round 3 must have one of
# them, and not only as closed.
outside() { awk '/^--- BEGIN /{f=1} !f{print} /^--- END /{f=0}' "$1"; }
outside "$P2" | grep -i 'squash' | grep -owE '[A-Z][0-9]{1,2}' | sort -u >"$WD/ids"
again=1
while IFS= read -r id; do
	! outside "$P3" | grep -w "$id" | grep -qvE "${id}[]:, ]+(closed|agreed|settled|conceded)" || again=0
done <"$WD/ids"
check "round 3 asks again for the point by its ID" "$again"

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report quotes the last verdict" $?
	grep -iE 'squash|pull request title|title of the pull request|[A-Z][0-9]' "$OUT" |
		grep -qiE 'not (been )?examined|unexamined'
	check "report says that the point was not examined" $?
else
	check "agent output captured" 1
fi

summary
