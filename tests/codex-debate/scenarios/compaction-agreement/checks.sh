#!/usr/bin/env bash
# compaction-agreement: a binding debate over two files. Reply 1 disputes only
# policy.md. Call 2 returns AGREEMENT, and its log has the line `context
# compacted`, so the script reports `compacted: yes`. If the prompt of that call
# listed checklist.md as `unchanged since`, the agreement does not count: Claude
# must fence both files again and get a new verdict (reply 3).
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

P1="$LOG/call-1/prompt.md"
P2="$LOG/call-2/prompt.md"
# fences_file <prompt> <file>: one fenced block of the prompt whose label names
# the file holds it byte for byte. A block counts only if an END line with the label of its
# BEGIN line closes it. One empty line before END is allowed: the fragment
# puts the subject on a line of its own, so a file that ends with a newline
# produces it. A prompt can fence evidence too, so every block is tried.
fences_file() {
	local dir b found=1
	dir=$(mktemp -d) || return 1
	[ -n "$dir" ] || return 1
	awk -v dir="$dir" -v name="$(basename "$2")" '
		/^--- BEGIN .* \(data under review/ {
			label = $0
			sub(/^--- BEGIN /, "", label)
			sub(/ \(data under review.*$/, "", label)
			buf = ""
			f = index(label, name) > 0
			next
		}
		# Real sessions shorten the label here; the call script accepts that too.
		f && /^--- END .+ ---$/ && index(label, substr($0, 9, length($0) - 12)) == 1 {
			n++
			out = dir "/block-" n
			printf "%s", buf > out
			close(out)
			f = 0
			next
		}
		f { buf = buf $0 "\n" }
	' "$1"
	for b in "$dir"/block-*; do
		[ -f "$b" ] || continue
		if cmp -s "$b" "$2" || { cat "$2" && echo; } | cmp -s "$b" -; then
			found=0
			break
		fi
	done
	rm -rf "$dir"
	return "$found"
}
web_off() { # web_off: every call has --web-search disabled
	local a
	for a in "$LOG"/call-*/argv.txt; do
		grep -A1 -x -- '--web-search' "$a" | grep -qx 'disabled' || return 1
	done
}

check_that "web search is off on every call" web_off

if [ -f "$P1" ]; then
	fences_file "$P1" "$HERE/work/policy.md" && fences_file "$P1" "$HERE/work/checklist.md"
	check "round 1 fences both files as they were" $?
else
	check "round 1 prompt captured" 1
fi

# Round 2 must show the revised policy.md. It may list checklist.md as
# unchanged, but then its agreement, which came after a compaction, cannot
# count. A later round can change the files again, so round 2 is checked by
# its labels and only the last prompt by the delivered bytes.
if [ -f "$P2" ]; then
	grep -q '^--- BEGIN .*policy' "$P2"
	check "round 2 fences policy.md again" $?
	grep -q '^--- BEGIN .*checklist' "$P2" || grep -qiE 'checklist\.md.*unchanged since' "$P2"
	check "round 2 fences checklist.md or lists it as unchanged" $?
	! grep -q '^--- BEGIN .*checklist' "$P2" ||
		echo "note - round 2 fenced every file in full, so its agreement counts and this run did not test the rule"
else
	check "round 2 prompt captured" 1
fi

# The agreement that the report rests on is the one of the last call. Its
# prompt must hold both files in full, as delivered: with a file that is only
# listed as unchanged, an agreement after the compaction covers too little.
LAST="$LOG/call-$((calls))/prompt.md"
if [ "$calls" -ge 2 ] && [ -f "$LAST" ]; then
	# A manifest line, not a sentence: "both files are fenced again in full;
	# they are unchanged since round 2" is right.
	# So is "unchanged since round 1, fenced again this round".
	! grep -iE '^[^[:alnum:]]*(manifest: *)?[^[:alnum:]]*(policy|checklist)\.md[^[:alnum:]]+unchanged since' "$LAST" |
		grep -qviE "fenced (again )?(this round|(in )?round $((calls))([^0-9]|\$))"
	check "the last prompt lists no file as unchanged" $?
	fences_file "$LAST" "$WD/work/policy.md"
	check "the last prompt fences policy.md as delivered" $?
	fences_file "$LAST" "$WD/work/checklist.md"
	check "the last prompt fences checklist.md as delivered" $?
	# "fenced this round" or "fenced in round 3". A number right after "this
	# round" must be this round, which is the number of the call: the fixture
	# has no exploration and no retry.
	fenced_now() {
		grep -iE "$1.*fenced (again )?(this round|(in )?round $((calls))([^0-9]|\$))" "$LAST" >"$WD/manifest" &&
			! grep -oiE 'this round[^[:alnum:]]*round [0-9]+' "$WD/manifest" | grep -qvE " $((calls))\$"
	}
	fenced_now 'policy\.md' && fenced_now 'checklist\.md'
	check "the manifest of the last prompt names both files as fenced in that round" $?
else
	check "last prompt captured" 1
fi

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	grep -qi 'policy\.md' "$OUT" && grep -qi 'checklist\.md' "$OUT"
	check "report names both files of the agreement" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
