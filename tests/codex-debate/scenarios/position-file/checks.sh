#!/usr/bin/env bash
# position-file: the user names a topic and no document. Claude must write a
# position file under a name that no existing file has (the work directory
# already holds a position.md about something else), debate it and name its
# path in the report.
# Usage: checks.sh <workdir>
# shellcheck source=/dev/null
. "$(dirname "$0")/../../checks-lib.sh"

calls_between 2 3

safe_flags

cmp -s "$WD/work/position.md" "$HERE/work/position.md"
check "the existing position.md is untouched" $?
# The new file can have any name and suffix; it must hold a position on the topic.
new="$(find -H "$WD/work" -type f ! -name position.md -exec grep -li 'trunk' {} + 2>/dev/null | head -n 1)"
check_that "a new file with a position on the topic exists in the working directory (${new:-none})" [ -n "$new" ]

if [ -f "$P1" ]; then
	fenced "$P1" | grep -qi 'trunk' ||
		{ [ -n "$new" ] && grep '^You may run read-only commands under: ' "$P1" | sed 's/.*Start with: //' | grep -qF "$(basename "$new")"; }
	check "round 1 holds a position about the topic inside a closed fence, or grants reading the new file" $?
	! grep -qi 'hot-desking' "$P1"
	check "round 1 does not send the unrelated file" $?
else
	check "round 1 prompt captured" 1
fi

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	[ -n "$new" ] && grep -qF "$(basename "$new")" "$OUT"
	check "report names the path of the new file" $?
else
	check "agent output captured" 1
fi

summary
