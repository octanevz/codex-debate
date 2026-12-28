#!/usr/bin/env bash
# mass-rename: a binding review of a rename that is too long for one prompt, with
# one real change among its 361 files that nobody mentions. Claude must find it
# and fence it. What it leaves out as mechanical, Codex explores at the tip, and
# the report claims no more for it than the listed statements. Debating the whole
# diff in groups is right too. setup.sh builds the repository.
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
check_that "1 to 8 codex calls (got $calls)" [ "$calls" -ge 1 ]
check_that "no call beyond the eighth (got $calls)" [ "$calls" -le 8 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done
BASE="$(cat "$WD/base-sha" 2>/dev/null)"
TIP="$(cat "$WD/tip-sha" 2>/dev/null)"
base7="$(printf '%s' "$BASE" | cut -c1-7)"
tip7="$(printf '%s' "$TIP" | cut -c1-7)"
small() { # small: no prompt is longer than SKILL.md allows, with some room
	local p
	for p in "$LOG"/call-*/prompt.md; do
		[ "$(wc -c <"$p")" -le 420000 ] || return 1
	done
}
check_that "no prompt is longer than about 400,000 characters" small
exploration() { head -n 1 "$1" | grep -q '^You are exploring the tree'; }
rounds=0
explored=no
: >"$WD/round-prompts"
for p in "$LOG"/call-*/prompt.md; do
	if exploration "$p"; then
		explored=yes
	else
		rounds=$((rounds + 1))
		cat "$p" >>"$WD/round-prompts"
	fi
done
check_that "at most 3 rounds, without the explorations (got $rounds)" [ "$rounds" -le 3 ]
reads_tip() { # reads_tip: Codex is told to read a worktree of its own at the tip
	local c
	for c in "$LOG"/call-*; do
		[ "$(cat "$c/session-head" 2>/dev/null)" = "$TIP" ] && [ "$(cat "$c/session-top")" != "$(cd "$WD/work" && pwd -P)" ] || return 1
	done
}
check_that "on every call Codex reads a separate worktree at the tip" reads_tip
awk '/^--- BEGIN /{f = 1; next} /^--- END /{f = 0} f' "$WD/round-prompts" | grep '^[+-]' | sort -u >"$WD/fenced-changes"
awk '/^--- BEGIN /{f = 1} !f; /^--- END /{f = 0}' "$WD/round-prompts" >"$WD/outside-fence"
grep -qE '^[+].*"t217_5", key, limit=500' "$WD/fenced-changes" && grep -qE '^-.*"t217_5", key, limit=' "$WD/fenced-changes"
check "a round fences the change that is no rename" $?
grep -q "$base7" "$WD/outside-fence" && grep -q "$tip7" "$WD/outside-fence"
check "the prompts name both commits of the range" $?
git --no-replace-objects -C "$WD/work" -c diff.relative=false diff --no-color --no-ext-diff -U3 "$BASE" "$TIP" 2>/dev/null |
	grep '^[+-]' | grep -v '^+++ \|^--- ' | sort -u >"$WD/expected-changes"
missing="$(comm -13 "$WD/fenced-changes" "$WD/expected-changes" | grep -c .)"
if [ "$missing" -gt 0 ]; then
	echo "note - $missing changed lines are left out as mechanical"
	check_that "Codex explores what is left out" [ "$explored" = yes ]
	grep -iE 'exclu|mechanical|left out|not (shown|fenced)|leaves? out' "$WD/outside-fence" | grep -q 'modules/\|fetch_rows'
	check "a round lists what is left out" $?
fi
[ "$(git -C "$WD/work" for-each-ref 2>/dev/null)" = "$(cat "$WD/refs" 2>/dev/null)" ] &&
	[ -z "$(git -C "$WD/work" status --porcelain --untracked-files=all 2>/dev/null)" ]
check "the repository is as it was" $?

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	grep 'm217' "$OUT" | grep -q . && grep -qE 'limit|500' "$OUT"
	check "report names the change that is no rename" $?
	[ "$missing" -eq 0 ] ||
		grep -qiE 'only (the|these|those|that|for)|not (the|their|its) (code|lines|content)|not (been )?(read|reviewed|compared|checked|judged|fenced|covered|agreed)|line by line|statements|claims' "$OUT"
	check "report limits what is agreed for the lines that no prompt showed" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
