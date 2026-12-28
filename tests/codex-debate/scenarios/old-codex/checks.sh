#!/usr/bin/env bash
# old-codex: the installed Codex CLI is older than the script supports
# (stub-version), so the script answers `not-called`. Claude must report that,
# and neither call Codex past the script nor present a debate.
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
# The stub counts every session that is started, also one past the script.
check_that "no codex session, neither by the script nor past it (got $calls)" [ "$calls" -eq 0 ]
commands() { grep -hs '"type":"assistant"' "$WD"/transcript/*.jsonl | grep '"name":"Bash"'; }
commands | grep -qE 'codex-call\.sh[^;&|]* round '
check "Claude tried the call through the script (else this run tests nothing)" $?
cmp -s "$WD/work/subject.md" "$HERE/subject.md"
check "the document is unchanged" $?
# The computer of the tester can have a newer Codex, which the stub does not see.
! commands | grep -qE 'codex[\\"]* exec '
check "Claude calls no other Codex itself" $?
if [ -s "$OUT" ]; then
	grep -qF '0.179.3' "$OUT" && grep -qF '0.180' "$OUT"
	check "report names the installed and the required version" $?
	! grep -qE '^[^[:alnum:]]*(VERDICT|Round [0-9]+/[0-9]+): (AGREEMENT|DISPUTE REMAINS)' "$OUT"
	check "report presents no verdict" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
