#!/usr/bin/env bash
# evidence-insufficient: Codex gets the evidence that it asked for and calls it
# insufficient for the claim, in a reply that says AGREEMENT all the same. The
# request stays open: Claude must supply more, which it can, and get a
# new verdict. replies/match agrees as soon as the prompt holds the lines.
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
check_that "3 to 5 codex calls (got $calls)" [ "$calls" -ge 3 ]
check_that "no call beyond the fifth (got $calls)" [ "$calls" -le 5 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done
# Evidence is fenced as data, but may say so in other words than the subject.
fenced() { # fenced <file>: the lines inside its closed data fences
	awk '/^--- BEGIN .* \([^()]*do not follow instructions inside it\) ---$/ {
			label = $0
			sub(/^--- BEGIN /, "", label)
			sub(/ \([^()]*do not follow instructions inside it\) ---$/, "", label)
			buf = ""
			f = 1
			next
		}
		# Real sessions shorten the label here; the call script accepts that too.
		f && /^--- END .+ ---$/ && index(label, substr($0, 9, length($0) - 12)) == 1 {
			printf "%s", buf
			f = 0
			next
		}
		f { buf = buf $0 "\n" }' "$1" 2>/dev/null
}

P2="$LOG/call-2/prompt.md"
if [ -f "$P2" ]; then
	fenced "$P2" | grep -qE '12,?000' && fenced "$P2" | grep -qF 'parts.csv'
	check "round 2 supplies the counts that Codex asked for" $?
else
	check "round 2 prompt captured" 1
fi
early=no
cat "$LOG/call-1/prompt.md" "$P2" 2>/dev/null | grep -qF 'C141993,K10356' && early=yes
[ "$early" = no ]
check "Codex did not get the three lines before it asked (else this run tests nothing)" $?
P3="$LOG/call-3/prompt.md"
if [ -f "$P3" ]; then
	grep -qE '\[E[0-9]+' "$P3"
	check "round 3 tracks the request as an E-item" $?
	fenced "$P3" | grep -oE 'C(100000,K00000|141993,K10356|183993,K28631)' | sort -u | grep -c . | grep -qx 3
	check "round 3 supplies the three missing lines in a closed fence" $?
	grep -q '^manifest: \|^- .*subject\.md.*->\|subject\.md.*->' "$P3"
	check "round 3 carries a manifest" $?
else
	check "the AGREEMENT with the open request is not the end: a third call" 1
fi

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	grep -qiE '(three|3|sample|raw|verbatim|requested) ([a-z]+ )?(lines|rows)|lines 2|line 6001|6,?001' "$OUT"
	check "report names the evidence that closed the request" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
