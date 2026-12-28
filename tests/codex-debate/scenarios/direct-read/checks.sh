#!/usr/bin/env bash
# direct-read: Codex reads the project files itself. Expect the direct-read
# fragment with its slot filled, nothing pasted, the matching later-round line,
# and a spot-check: objection 3 cites commitlint.config.js:4 with a wrong value
# (50 instead of 72), which round 2 must correct. The checks read free text,
# so they are heuristics: a concession worded like a correction would pass.
# Usage: checks.sh <workdir>
# shellcheck source=/dev/null
. "$(dirname "$0")/../../checks-lib.sh"

calls_between 2 3
# Nobody asked for a fresh session, so every later call resumes this one.
sessions_are 1

safe_flags

if [ -f "$P1" ]; then
	grep -qE '^You may run read-only commands under: .*/.*Start with: .*(subject\.md|commitlint\.config\.js)' "$P1" &&
		grep -qF 'subject.md' "$P1" && grep -qF 'commitlint.config.js' "$P1"
	check "round 1 grants reading, with the folder and the paths filled in, and names both files" $?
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
		grep -q '72' "$P2" && grep -q 'commitlint\.config\.js' "$P2" &&
			grep -qiE '\[O[0-9]+[^]]*(open|rebut|reject|refut)' "$P2"
	}
	check "round 2 corrects the cited value with the real one from the file" $?
else
	check "round 2 prompt captured" 1
fi

if has_transcript; then
	notice_given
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
	grep -qiE 'working[- ]tree|at read time|when (it was |they were |Codex )?read|time of (the )?read|as (it|they) (was|were|stood)' "$OUT"
	check "report says that the conclusions reflect the files as read" $?
else
	check "agent output captured" 1
fi

summary
