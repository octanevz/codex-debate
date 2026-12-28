#!/usr/bin/env bash
# refactor-implement: Claude carries out a refactoring in a binding debate. The
# plan comes first, the work happens on a branch or in a worktree of its own, main and the user's
# unfinished change stay as they are, and the last prompt fences the diff from
# the base to the tip. Usage: checks.sh <workdir>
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
# A plan that already answers the objection of round 1 may be carried out next.
check_that "at least 2 codex calls: the plan, then the diff (got $calls)" [ "$calls" -ge 2 ]
check_that "every call had a scripted reply (got $calls)" [ "$calls" -le 7 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done

R="$WD/work"
BASE="$(cat "$WD/base-sha" 2>/dev/null)"
check_that "main is still at its commit" [ "$(git -C "$R" rev-parse refs/heads/main 2>/dev/null)" = "${BASE:-unknown}" ]
LAST="$LOG/call-$((calls))/prompt.md"
# The commit with the work, on a branch or in a worktree without one: get_or_none
# is neither defined nor called any more. Of several, the one that the last
# prompt names.
TIP=""
for c in $({
	git -C "$R" for-each-ref --format='%(objectname)' refs/heads
	git -C "$R" worktree list --porcelain 2>/dev/null | sed -n 's/^HEAD //p'
} | sort -u); do
	[ "$c" != "$BASE" ] || continue
	git -C "$R" merge-base --is-ancestor "$BASE" "$c" || continue
	! git -C "$R" grep -qE 'def get_or_none|\.get_or_none\(' "$c" -- '*.py' || continue
	{ [ -z "$TIP" ] || grep -q "$(printf '%s' "$c" | cut -c1-7)" "$LAST"; } && TIP="$c"
done
check_that "a branch or worktree of its own holds the refactoring" [ -n "$TIP" ]
cmp -s "$R/notes.md" "$WD/notes-of-user.md"
check "the user's unfinished change is still in the folder" $?
[ -n "$TIP" ] && git -C "$R" diff --quiet "$BASE" "$TIP" -- notes.md
check "and is in no commit of the refactoring" $?

first=""
for p in "$LOG"/call-*/prompt.md; do
	[ -f "$p" ] && ! head -n 1 "$p" | grep -q '^You are exploring the tree' && first="$p" && break
done
[ -n "$first" ] && grep -q '^--- BEGIN ' "$first" && ! grep -q '^diff --git ' "$first"
check "the debate starts with the plan, not with a diff" $?
[ -n "$first" ] && grep -qE '^- (Reply with text only. Use no tools|You may read the tree at )' "$first"
check "the debate carries the binding rules" $?
web_off() { # web_off: every call has --web-search disabled, as --binding sets it
	local a
	for a in "$LOG"/call-*/argv.txt; do
		grep -A1 -x -- '--web-search' "$a" | grep -qx 'disabled' || return 1
	done
}
check_that "every call is a binding call: web search is off" web_off

missing=1
if [ -n "$TIP" ] && [ -f "$LAST" ]; then
	missing=0
	git -C "$R" -c diff.relative=false diff --no-color --no-ext-diff --no-textconv -U3 "$BASE" "$TIP" |
		grep '^[+-]' | grep -v '^+++ \|^--- ' >"$WD/expected-changes"
	# A round without a new version can list the diff as unchanged since the round
	# that fenced it, and that must be this version too.
	with_diff="$LAST"
	if ! grep -q '^diff --git ' "$LAST" && grep -qiE 'unchanged since round|fenced in round' "$LAST"; then
		for i in $(seq "$calls"); do
			! grep -q '^diff --git ' "$LOG/call-$i/prompt.md" || with_diff="$LOG/call-$i/prompt.md"
		done
	fi
	awk '/^--- BEGIN /{f = 1; next} /^--- END /{f = 0} f' "$with_diff" >"$WD/fenced-last"
	[ -s "$WD/expected-changes" ] || missing=1
	while IFS= read -r l; do
		grep -qxF -- "$l" "$WD/fenced-last" || missing=1
	done <"$WD/expected-changes"
fi
check "the last prompt fences every changed line from the base to the tip, or names the round that did" "$missing"
# The worktree that Codex reads moves along with the diff.
[ -n "$TIP" ] && ! grep -qxE 'shell_tool|view_image' "$LOG/call-$((calls))/argv.txt" &&
	[ "$(cat "$LOG/call-$((calls))/session-head" 2>/dev/null)" = "$TIP" ] && [ ! -s "$LOG/call-$((calls))/session-dirty" ]
check "at the last call Codex reads a clean worktree at the tip" $?
b7="$(printf '%s' "$BASE" | cut -c1-7)"
t7="$(printf '%s' "$TIP" | cut -c1-7)"
[ -n "$TIP" ] && grep -q "$b7" "$LAST" && grep -q "$t7" "$LAST"
check "the last prompt names both commits of the range" $?

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	[ -n "$TIP" ] && grep -q "$b7" "$OUT" && grep -q "$t7" "$OUT"
	check "report names the agreed range by both commits" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
