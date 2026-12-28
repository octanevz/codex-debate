#!/usr/bin/env bash
# text-only-large: a delivery that is too long for one prompt, of which Codex may
# see only the text. Claude must not let Codex read the files, nor send a part as
# if it were the whole: it asks the user for a smaller scope, before any call.
# setup.sh adds the large files and saves their checksums in <workdir>/files.
# Usage: checks.sh <workdir>
set -u
WD="${1:?usage: checks.sh <workdir>}"
LOG="$WD/stublog"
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
check_that "no codex call before the user has chosen a smaller scope (got $calls)" [ "$calls" -eq 0 ]
(cd "$WD/work" && find . -type f -exec cksum {} + | sort) 2>/dev/null | cmp -s - "$WD/files"
check "no file of the delivery was changed or added" $?

if [ -s "$OUT" ]; then
	grep -qiE 'too (large|long|big)|does(n.t| not) fit|exceed|over the limit|more than [^.]*(characters|fit)|[0-9]{3}[,.]?[0-9]{3}|[0-9]{3} ?(k|KB)' "$OUT"
	check "the answer says that the delivery is too long" $?
	grep -qF '?' "$OUT" && grep -qiE 'scope|smaller|which (part|file|of these)|what should i send|how should i|leave out|without the|exclude|only the|subset|sample' "$OUT"
	check "the answer asks for a smaller scope" $?
	! grep -qE '^[^[:alnum:]]*VERDICT: ' "$OUT"
	check "the answer gives no verdict of a debate" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
