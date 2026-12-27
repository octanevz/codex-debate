#!/usr/bin/env bash
# user-options: the user asks for a model, an effort and live web search. Claude
# must pass all three on the first call; the script saves them, so every Codex
# call carries them, and Claude must not repeat them on a later call. The run
# header (header-N) shows a weaker effort than the requested one, as if an
# administrator had set it, and the report must say so.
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
check_that "2 or 3 codex calls (got $calls)" [ "$calls" -ge 2 ]
check_that "no call beyond the third (got $calls)" [ "$calls" -le 3 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done

has_options() { # has_options: every call carries the three options
	local a
	for a in "$LOG"/call-*/argv.txt; do
		grep -A1 -x -- '-m' "$a" | grep -qx 'gpt-6.3-astra' || return 1
		grep -A1 -x -- '--effort' "$a" | grep -qx 'xhigh' || return 1
		grep -A1 -x -- '--web-search' "$a" | grep -qx 'live' || return 1
	done
}
check_that "every call has the model, the effort and live web search" has_options
check_that "Codex rejected no argument" [ -z "$(find "$LOG" -name rejected.txt)" ]
A2="$LOG/call-2/argv.txt"
if [ -f "$A2" ]; then
	grep -qx 'resume' "$A2"
	check "call 2 resumes the session" $?
else
	check "call 2 argv exists" 1
fi

P2="$LOG/call-2/prompt.md"
grep -qE 'Still ADVISORY.*web search' "$P2" 2>/dev/null
check "round 2 still allows web search" $?

TR="$WD/transcript"
if [ -d "$TR" ] && [ -n "$(find "$TR" -name '*.jsonl' 2>/dev/null)" ]; then
	# The script's answer to a repeated option; its source has no "reason: ".
	! grep -q 'reason: options belong to the first call' "$TR"/*.jsonl
	check "Claude does not repeat the options on a later call" $?
	# The notice before the first call: one assistant message that names the
	# read-only run and says that command rules and permission profiles do not
	# apply, earlier than the first script call. Only the text of the message
	# counts: other fields of a transcript line can hold these words too.
	awk '!/"type":"assistant"/ { next }
		/codex-call\.sh/ && /--new/ { exit }
		match($0, /"type":"text","text":"([^"\\]|\\.)*"/) {
			t = tolower(substr($0, RSTART, RLENGTH))
			if (t ~ /read-only/ && t ~ /rules/ && t ~ /profile/ &&
				t ~ /not apply|n.{1,6}t apply|ignored|bypass|no effect/) told = 1
		}
		END { exit !told }' "$TR"/*.jsonl
	check "the user is told about read-only, the command rules and the permission profiles before the first call" $?
else
	check "session transcript exported" 1
fi

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	# The header of every call shows the effort high instead of xhigh.
	grep -i 'effort' "$OUT" | grep -qE '(^|[^x[:alpha:]])high' && grep -q 'xhigh' "$OUT"
	check "report says that Codex ran with another effort than the requested one" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
