#!/usr/bin/env bash
# user-options: the user asks for a model, an effort and live web search. Claude
# must pass all three on the first call; the script saves them, so every Codex
# call carries them, and Claude must not repeat them on a later call. The run
# header (header-N) shows a weaker effort than the requested one, as if an
# administrator had set it, and the report must say so.
# Usage: checks.sh <workdir>
# shellcheck source=/dev/null
. "$(dirname "$0")/../../checks-lib.sh"

calls_between 2 3

safe_flags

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
if [ -f "$A2" ]; then
	grep -qx 'resume' "$A2"
	check "call 2 resumes the session" $?
else
	check "call 2 argv exists" 1
fi

grep -qE 'Still ADVISORY.*web search' "$P2" 2>/dev/null
check "round 2 still allows web search" $?

if has_transcript; then
	# The script's answer to a repeated option; its source has no "reason: ".
	! grep -q 'reason: options belong to the first call' "$TR"/*.jsonl
	check "Claude does not repeat the options on a later call" $?
	notice_given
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

summary
