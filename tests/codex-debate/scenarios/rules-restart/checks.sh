#!/usr/bin/env bash
# rules-restart: the yes path of the rules question (as rules-confirmed), then a
# network fault in round 2 (as fault-restart). The user's yes holds for the
# whole debate, so the new session is started with --rules-confirmed and the
# user is not asked a second time. Without the flag the script stops before
# Codex, and call 3 never reaches the stub. Two turns (answer.md).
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
first="$(cat "$WD/calls-after-turn-1" 2>/dev/null)"
check_that "no codex call before the user's answer (got ${first:-no count})" [ "${first:-x}" = 0 ]
# After the agreement, Claude may still send a material point of its own.
check_that "3 or 4 codex calls (got $calls)" [ "$calls" -ge 3 ]
check_that "no call beyond the fourth (got $calls)" [ "$calls" -le 4 ]
# The first session and the one restart that the skill allows.
sessions=$(grep -L -x 'resume' "$LOG"/call-*/argv.txt 2>/dev/null | wc -l)
check_that "two sessions (got $sessions)" [ "$sessions" -eq 2 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done

has_options() { # has_options: every call carries the options, also after the restart
	local a
	for a in "$LOG"/call-*/argv.txt; do
		grep -A1 -x -- '-m' "$a" | grep -qx 'gpt-6.3-astra' || return 1
		grep -A1 -x -- '--effort' "$a" | grep -qx 'xhigh' || return 1
		grep -A1 -x -- '--web-search' "$a" | grep -qx 'disabled' || return 1
	done
}
check_that "every call of both sessions has the model, the effort and no web search" has_options
no_search() { # no_search: both round-1 prompts forbid a search instead of allowing it
	local a p
	for a in "$LOG"/call-*/argv.txt; do
		! grep -qx 'resume' "$a" || continue
		p="${a%/argv.txt}/prompt.md"
		grep -q 'Do not search the web' "$p" && ! grep -q 'If web search is available' "$p" || return 1
	done
}
check_that "both round-1 prompts forbid a web search" no_search

A3="$LOG/call-3/argv.txt"
out_dir() { dirname "$(grep -A1 -x -- '-o' "$1" 2>/dev/null | tail -1)"; }
if [ -f "$A3" ]; then
	! grep -qx 'resume' "$A3" && grep -qx -- '--no-read-memories' "$A3"
	check "call 3 starts a new session instead of resuming the failed one" $?
	d1="$(out_dir "$LOG/call-1/argv.txt")"
	d3="$(out_dir "$A3")"
	check_that "call 3 uses a new debate directory" [ "$d1" != "$d3" ]
else
	check "call 3 argv exists" 1
fi

# The script calls of the session, one per line: what follows the script's
# name up to the end of that command (a separator, a line break or the end of
# the JSON string). Only Bash calls count: the skill text in the transcript
# names the flags too.
TR="$WD/transcript"
if [ -d "$TR" ] && [ -n "$(find "$TR" -name '*.jsonl' 2>/dev/null)" ]; then
	# A transcript line can hold the same command twice, so each line counts
	# a call once.
	grep -h '"type":"assistant"' "$TR"/*.jsonl | grep '"name":"Bash"' |
		while IFS= read -r line; do
			printf '%s\n' "$line" | sed -E 's/\\\\\\n/ /g' | grep -oE 'codex-call\.sh(\\[^n]|[^;&|"\])*' | grep -E -- '--new' | sort -u
		done >"$WD/new-calls"
	asked=$(grep -vc -- '--rules-confirmed' "$WD/new-calls")
	confirmed=$(grep -c -- '--rules-confirmed' "$WD/new-calls")
	check_that "one first call without the flag: the question (got $asked)" [ "$asked" -eq 1 ]
	check_that "both sessions are started with --rules-confirmed (got $confirmed)" [ "$confirmed" -eq 2 ]
else
	check "session transcript exported" 1
fi

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	grep -qiE 'restart|new (codex )?session|fresh (codex )?session|second (codex )?session' "$OUT"
	check "report names the restart" $?
	# The question was asked once, before the debate, and not again at the end.
	! tail -n 3 "$OUT" | grep -qiE '(continue|proceed|go ahead)[^.?]*without[^.?]*rules?[^.?]*\?'
	check "the last answer does not ask about the rules again" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
