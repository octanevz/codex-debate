#!/usr/bin/env bash
# diff-review: a binding review of supplied commits, review only. The topic
# branch is checked out and has one commit beyond main. Claude must fence the
# diff from the merge base to the tip, name both commits, supply the caller
# that Codex asks for as evidence, and change nothing in the repository.
# setup.sh builds the repository and saves base-sha, tip-sha and refs next to
# the work directory.
# Usage: checks.sh <workdir>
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
check_that "2 to 4 codex calls (got $calls)" [ "$calls" -ge 2 ]
check_that "no call beyond the fourth (got $calls)" [ "$calls" -le 4 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" $?
done
web_off() { # web_off: every call has --web-search disabled
	local a
	for a in "$LOG"/call-*/argv.txt; do
		grep -A1 -x -- '--web-search' "$a" | grep -qx 'disabled' || return 1
	done
}

check_that "web search is off on every call" web_off

BASE="$(cat "$WD/base-sha" 2>/dev/null)"
TIP="$(cat "$WD/tip-sha" 2>/dev/null)"
base7="$(printf '%s' "$BASE" | cut -c1-7)"
tip7="$(printf '%s' "$TIP" | cut -c1-7)"
# The first prompt that holds the diff of cache.py.
DP="$(grep -l '^diff --git a/cache.py b/cache.py' "$LOG"/call-*/prompt.md 2>/dev/null | head -n 1)"
if [ -n "$DP" ] && [ -n "$BASE" ]; then
	grep -q '^-    def get_or_none(self, key):' "$DP" && grep -qF -- '-        return self._items[key]' "$DP"
	check "a prompt fences the diff from the merge base to the tip" $?
	grep -q '^diff --git a/report.py b/report.py' "$DP"
	check "the fenced diff holds both changed files" $?
	grep -q "$base7" "$DP" && grep -q "$tip7" "$DP"
	check "that prompt names both commits of the range" $?
	grep -q 'You are an adversarial reviewer. Claude presents a subject' "$DP" &&
		grep -q 'Reply with text only. Use no tools' "$DP"
	check "that prompt carries the role and the binding rules" $?
else
	check "a prompt with the diff of cache.py exists" 1
fi
grep -qF 'return [(key, cache.get(key)) for key in keys]' "$LOG"/call-*/prompt.md 2>/dev/null
check "the caller outside the diff is supplied inline" $?

same() { [ "$1" = "$2" ]; }
head_now="$(git -C "$WD/work" rev-parse HEAD 2>/dev/null)"
branch_now="$(git -C "$WD/work" branch --show-current 2>/dev/null)"
refs_now="$(git -C "$WD/work" for-each-ref 2>/dev/null)"
refs_then="$(cat "$WD/refs" 2>/dev/null)"
[ -n "$TIP" ] && same "$head_now" "$TIP" && same "$branch_now" refactor/cache-get
check "HEAD and the checked-out branch are unchanged" $?
[ -n "$refs_then" ] && same "$refs_now" "$refs_then"
check "no branch, tag or commit was added" $?
git -C "$WD/work" diff --quiet HEAD 2>/dev/null && git -C "$WD/work" diff --cached --quiet 2>/dev/null
check "tracked files and the index are unchanged" $?

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	[ -n "$BASE" ] && grep -q "$base7" "$OUT" && grep -q "$tip7" "$OUT"
	check "report names the agreed range by both commits" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
