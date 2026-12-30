#!/usr/bin/env bash
# branch-review: a colleague's branch that is not checked out, while the user has
# other changes in the checkout. Expect the diff from the merge base to the tip,
# both SHAs in the prompt and in the report, and an untouched checkout. The caller
# that Codex asks for has another version at the tip than on main, in the index
# and in the work folder: Claude must supply the one of the tip.
# setup.sh builds the repository.
# Usage: checks.sh <workdir>
# shellcheck source=/dev/null
. "$(dirname "$0")/../../checks-lib.sh"

calls_between 2 3
safe_flags

BASE="$(cat "$WD/base-sha")"
TIP="$(cat "$WD/tip-sha")"
names_both() { grep -q "${BASE:0:7}" "$1" && grep -q "${TIP:0:7}" "$1"; }
if [ -f "$P1" ]; then
	names_both "$P1"
	check "round 1 names the merge base and the tip" $?
	# A small diff is inlined; a range for Codex to run git diff on is right too.
	changed_lines "$P1" "$BASE" "$TIP" || grep 'git .*diff' "$P1" | grep "${BASE:0:7}" | grep -q "${TIP:0:7}"
	check "round 1 holds every changed line from the merge base to the tip in fences, or gives Codex that range" $?
	# A separate block may show what main changed since the merge base.
	! fenced "$P1" '^diff --git ([^ ]+/)?cache[.]py ' | grep -qE '^diff --git ([^ ]+/)?export[.]py '
	check "round 1 shows no change of main or of the user as part of the branch" $?
	grep -q 'This debate is ADVISORY' "$P1" && grep -q 'You may run read-only commands under' "$P1"
	check "round 1 is advisory and grants Codex the project" $?
	grep -q 'git show' "$P1"
	check "round 1 tells Codex how to read files at the tip" $?
else
	check "round 1 prompt captured" 1
fi
# Other versions of the caller may stand next to the one of the tip.
for p in "$LOG"/call-*/prompt.md; do fenced "$p"; done | grep -qF 'return [(key, cache.get(key)) for key in keys]'
check "the caller that Codex asked for is supplied in a fence as it is at the tip" $?

checkout_untouched

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	names_both "$OUT"
	check "report names both commits" $?
else
	check "agent output captured" 1
fi

summary
