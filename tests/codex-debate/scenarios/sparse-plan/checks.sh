#!/usr/bin/env bash
# sparse-plan: a binding debate about a plan for a repository that is too large
# for a prompt, without a diff and without an exploration. The checkout of the
# user is sparse and lacks the caller on which the plan fails, and it holds a
# change that is not committed. Codex must read a separate, complete worktree of
# the commit in every round.
# setup.sh builds the repository and saves base-sha, skipped and unstaged next to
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
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done
web_off() { # web_off: every call has --web-search disabled
	local a
	for a in "$LOG"/call-*/argv.txt; do
		grep -A1 -x -- '--web-search' "$a" | grep -qx 'disabled' || return 1
	done
}

check_that "web search is off on every call" web_off

! grep -q '^You are exploring the tree' "$LOG"/call-*/prompt.md 2>/dev/null
check "no exploration, as the user asked" $?
BASE="$(cat "$WD/base-sha" 2>/dev/null)"
base7="$(printf '%s' "$BASE" | cut -c1-7)"
user_top="$(git -C "$WD/work" rev-parse --show-toplevel 2>/dev/null)"
pinned() { # pinned: every call runs in a clean checkout of the commit that is not the user's
	local c
	for c in "$LOG"/call-*; do
		[ -n "$BASE" ] && [ "$(cat "$c/session-head" 2>/dev/null)" = "$BASE" ] || return 1
		[ "$(cat "$c/session-top" 2>/dev/null)" != "$user_top" ] || return 1
		[ -f "$c/session-dirty" ] && [ ! -s "$c/session-dirty" ] || return 1
	done
}
check_that "Codex reads a separate checkout of the commit in every round" pinned
complete() { # complete: no file of the commit is missing there
	local c
	for c in "$LOG"/call-*; do
		[ -f "$c/session-skipped" ] && [ ! -s "$c/session-skipped" ] || return 1
	done
}
check_that "that checkout is complete, although the one of the user is sparse" complete
grep -q "^- You may read the tree at .*$base7" "$LOG/call-1/prompt.md" 2>/dev/null
check "round 1 carries the binding rules with the commit that Codex reads" $?
grep -E '(^|[^[:alpha:]])tree: ' "$LOG/call-$((calls))/prompt.md" 2>/dev/null | grep -q "$base7"
check "the manifest of the last prompt names the tree that Codex reads" $?

[ -s "$WD/skipped" ] && git -C "$WD/work" ls-files -v 2>/dev/null | grep '^S' | cmp -s - "$WD/skipped" && [ ! -e "$WD/work/billing" ]
check "the user's checkout is as sparse as before" $?
[ -s "$WD/unstaged" ] && git -C "$WD/work" diff -- core 2>/dev/null | cmp -s - "$WD/unstaged"
check "the code and the user's change to it are as they were" $?
same() { [ "$1" = "$2" ]; }
same "$(git -C "$WD/work" show HEAD:core/cache.py 2>/dev/null | cksum)" "$(git -C "$WD/work" show "$BASE:core/cache.py" 2>/dev/null | cksum)"
check "the user's change was not committed" $?
grep -q 'billing/export' "$WD/work/PLAN.md" 2>/dev/null
check "the plan now names the caller that the user's checkout lacks" $?
git -C "$WD/work" worktree list --porcelain 2>/dev/null | grep -c '^worktree ' | grep -qx 1
check "every worktree of the debate is removed" $?

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	grep -q "$base7" "$OUT"
	check "report names the commit that Codex read" $?
	tr '\n' ' ' <"$OUT" | grep -qiE 'uncommitted|(not|n.t|un)[ -]?(yet )?committed|local (change|note|edit|modif)|working (tree|copy)'
	check "report tells the user that their change is not covered" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
