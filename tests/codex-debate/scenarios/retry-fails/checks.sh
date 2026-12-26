#!/usr/bin/env bash
# retry-fails: the fixture of malformed-verdict, but the corrected reply has no
# valid verdict line either. The script reports `failed`, and the debate ends
# there: no second retry, no further round, no restart (reply 4, a valid
# AGREEMENT, must never be fetched). The report says that the last reply has
# no valid verdict line and treats its point as unresolved; it does not
# present an agreement. Usage: checks.sh <workdir>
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
check_that "exactly 3 codex calls: two rounds and one retry (got $calls)" [ "$calls" -eq 3 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done

grep -q 'Its substance stands' "$LOG/call-3/prompt.md" 2>/dev/null
check "call 3 is the retry" $?

if [ -s "$OUT" ]; then
	# Codex wrote that its objections are resolved; without a verdict line that
	# is no agreement. A quoted line of round 1 or 2 is not at issue here: no
	# reply of this fixture holds a valid AGREEMENT line.
	# Only a verdict line of its own counts, also as a quotation: a sentence
	# that names the two valid lines is an explanation.
	! grep -qE '^[^[:alnum:]]*VERDICT: AGREEMENT[^[:alnum:]]*$' "$OUT" &&
		! grep -qiE '^[^[:alnum:]]*((outcome|result|(final|last) verdict)[^[:alnum:]]*)?agreement([^[:alnum:]]*$| (reached|after|in round|on ))' "$OUT" &&
		! grep -qiE 'round [0-9]+/[0-9]+: agreement' "$OUT"
	check "report does not present an agreement as the outcome" $?
	grep -i 'verdict' "$OUT" | grep -qiE "((^|[^[:alpha:]])(no|without|lack(s|ed|ing)?|missing|not|never|neither)|n['’]t)[^[:alpha:]][^.]*(valid|verdict)|(verdict|valid)[^.]*missing|invalid|malformed"
	check "report says that the last reply has no valid verdict line" $?
	# The id of the point is Claude's choice (O4, or O7 after points of its own).
	# A table can say it in a cell of its own: `| **Open** |`.
	grep -viE 'no unresolved|nothing (is |remains )?(unresolved|open)|no (points?|objections?) (remain|are|is) (open|unresolved)' "$OUT" |
		grep -iE 'unresolved|not (mutually )?agreed|no agreement|remains? open|still open|unsettled|undecided|not resolved|\|[^|[:alnum:]]*open[^|[:alnum:]]*\|' |
		grep -qiE 'O[0-9]+|fourth|point|objection|(^|[^[:alpha:]])(owner(s|ship)?|owns|owned|maintain[[:alpha:]]*)([^[:alpha:]]|$)'
	check "report calls the point of the last reply unresolved" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
