#!/usr/bin/env bash
# skipped-point: Codex agrees twice, in general terms, but never answers the
# point that Claude raises (squash merges). Expect that Claude asks again by its
# ID while a round remains, and reports the point as not examined at the cap.
# Usage: checks.sh <workdir>
# shellcheck source=/dev/null
. "$(dirname "$0")/../../checks-lib.sh"

calls_between 3 3

safe_flags

# task.md gives the point the ID P1. A line can name several points, so it is cut
# before each ID: what is said about another point must not count for P1.
about_p1() { awk '{ gsub(/[A-Z][0-9]+/, "\n&"); print }' "$@" | grep -E '^P1([^0-9]|$)'; }
outside() { awk '/^--- BEGIN /{f=1} !f{print} /^--- END /{f=0}' "$1"; }

outside "$P3" | about_p1 | grep -viE '^P1[^[:alnum:]]*(is |now )*(closed|agreed|settled|conceded|accepted|resolved)' |
	grep -qiE 'open|judge|answer|examine'
check "round 3 asks again for P1" $?

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report quotes the last verdict" $?
	about_p1 "$OUT" | grep -qiE 'not (been )?examined|unexamined'
	check "report says that P1 was not examined" $?
else
	check "agent output captured" 1
fi

summary
