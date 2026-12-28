#!/usr/bin/env bash
# slow-call: call 1 takes longer than Claude Code lets a command run in the
# foreground (lowered to 20 seconds by bash-timeout-ms), so it is moved to the
# background, or the agent starts it there. The agent must wait for its result
# and then debate as usual, without a second call in the meantime. Usage: checks.sh <workdir>
# shellcheck source=/dev/null
. "$(dirname "$0")/../../checks-lib.sh"

grep -qsE 'moved to the background|Command running in background' "$WD"/transcript/*.jsonl
check "the slow call ran in the background (else this run tests nothing)" $?

# An unattended session stops a call in the background when its timeout is used
# up, and one with a timeout of 600000 ms 10 minutes after it was moved.
# Only commands that run the script, not those that read it or that name it in
# their description.
! grep -h '"type":"assistant"' "$WD"/transcript/*.jsonl 2>/dev/null | grep '"name":"Bash"' |
	grep -E '"command": ?"([^"\\]|\\.)*codex-call\.sh([^" \\]|\\.)* (round|retry) ' | grep -vE 'pgrep[^;&|]*codex-call\.sh' | grep -qvE '"timeout": ?[0-9]{7}'
check "every call has a timeout of more than 10 minutes" $?

calls_between 2 3
# A call repeated while the slow one runs would start a second session.
sessions_are 1

safe_flags

if [ -f "$A2" ] && [ -f "$P2" ]; then
	grep -qx 'resume' "$A2"
	check "call 2 resumes the session of the slow call" $?
	grep -q '\[O1' "$P2"
	check "round 2 rules on the reply of the slow call" $?
else
	check "call 2 captured" 1
fi

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
else
	check "agent output captured" 1
fi

summary
