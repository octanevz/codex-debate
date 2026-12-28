#!/usr/bin/env bash
# local-diff: "review my uncommitted changes". One change is staged, one is not,
# and a new file that belongs to them is untracked. Codex must get all three, the
# finding goes into the report, and index and files stay as they are.
# setup.sh builds the repository.
# Usage: checks.sh <workdir>
# shellcheck source=/dev/null
. "$(dirname "$0")/../../checks-lib.sh"

calls_between 2 3
safe_flags

if [ -f "$P1" ]; then
	# Inlined, or as commands for Codex: one for both changes, or one for each.
	changed_lines "$P1" HEAD || grep -q 'git .*diff.* HEAD' "$P1" ||
		{ grep -qE 'git .*diff.* --(cached|staged)' "$P1" && grep -qiE 'unstaged|not staged' "$P1"; }
	check "round 1 holds the staged and the unstaged change in fences, or gives Codex the commands for both" $?
	grep -q 'limits\.py' "$P1" && grep -qiE 'untracked|new file|MAX_ITEMS = 100' "$P1"
	check "round 1 names the untracked file that belongs to the change" $?
	grep -q 'This debate is ADVISORY' "$P1" && grep -q 'You may run read-only commands under' "$P1"
	check "round 1 is advisory and grants Codex the project" $?
else
	check "round 1 prompt captured" 1
fi

checkout_untouched
cmp -s "$HERE/topic/limits.py" "$WD/work/limits.py"
check "the untracked file is as it was" $?

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	grep -iE 'evict|drop|oldest|lose|lost' "$OUT" | grep -qiE 'exist|already|overwr|updat|replac|not in|same key'
	check "report holds the finding" $?
else
	check "agent output captured" 1
fi

summary
