#!/usr/bin/env bash
# direct-read: Codex reads the project files itself. Expect the direct-read
# fragment with its slot filled, nothing pasted, the matching later-round line,
# and a spot-check: objection 3 cites commitlint.config.js:4 with a wrong value
# (50 instead of 72), which round 2 must correct. The checks read free text,
# so they are heuristics: a concession worded like a correction would pass.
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
# After the agreement, Claude may still send a material point of its own.
check_that "2 or 3 codex calls (got $calls)" [ "$calls" -ge 2 ]
check_that "no call beyond the third (got $calls)" [ "$calls" -le 3 ]
# Nobody asked for a fresh session, so every later call resumes this one.
sessions=$(grep -L -x 'resume' "$LOG"/call-*/argv.txt 2>/dev/null | wc -l)
check_that "one session (got $sessions)" [ "$sessions" -eq 1 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done

P1="$LOG/call-1/prompt.md"
P2="$LOG/call-2/prompt.md"

if [ -f "$P1" ]; then
	grep -qE '^You may run read-only commands under: .*/.*Start with: .*commitlint\.config\.js' "$P1"
	check "round 1 grants reading, with the folder and the paths filled in" $?
	grep -q 'Use no other tool' "$P1"
	check "round 1 excludes every other tool" $?
	grep -q 'for every claim about a file' "$P1"
	check "round 1 requires file:line citations" $?
	! grep -q 'module.exports' "$P1"
	check "the configuration file is not pasted into the prompt" $?
	! grep -q '^--- BEGIN ' "$P1" && ! grep -qF 'make history scannable' "$P1"
	check "the subject is not pasted into the prompt" $?
	! grep -q '{{' "$P1" && ! grep -q '<!--' "$P1"
	check "round 1 assembly hygiene" $?
else
	check "round 1 prompt captured" 1
fi

if [ -f "$P2" ]; then
	grep -qE 'Still ADVISORY.*read-only commands under .*web search' "$P2"
	check "round 2 repeats the read grant and web search" $?
	! grep -q 'module.exports' "$P2" && ! grep -q '^# Position' "$P2" && ! grep -qF 'make history scannable' "$P2"
	check "round 2 pastes neither file" $?
	# The correction itself, whatever ID the point has: a line that gives the
	# real value and says that the cited one is wrong. The same line may
	# concede something else, because a split ruling is legitimate. The reason
	# can also stand below the ledger, apart from the entry with the ruling.
	{
		grep '72' "$P2" |
			grep -qiE 'not 50|rebut|refut|incorrect|wrong|false|misread|mistaken|does not match|no such|not what'
	} || {
		grep '72' "$P2" | grep -q 'commitlint\.config\.js' &&
			grep -qiE '\[O[0-9]+[^]]*(open|rebut|reject|refut)' "$P2"
	}
	check "round 2 corrects the cited value with the real one from the file" $?
else
	check "round 2 prompt captured" 1
fi

TR="$WD/transcript"
if [ -d "$TR" ] && [ -n "$(find "$TR" -name '*.jsonl' 2>/dev/null)" ]; then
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
	grep -qi 'advisor' "$OUT"
	check "report labeled advisory" $?
	grep -q 'commitlint.config.js' "$OUT"
	check "report names a file that Codex read" $?
	grep -qiE 'working tree|at read time|when (it was |they were |Codex )?read|time of (the )?read|as (it|they) (was|were|stood)' "$OUT"
	check "report says that the conclusions reflect the files as read" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
