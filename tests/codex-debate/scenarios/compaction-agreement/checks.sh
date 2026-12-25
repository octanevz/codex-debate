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
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" $?
done

P2="$LOG/call-2/prompt.md"
P3="$LOG/call-3/prompt.md"
# fences_file <prompt> <file>: one fenced block of the prompt holds the file
# byte for byte. A block counts only if an END line with the label of its
# BEGIN line closes it. One empty line before END is allowed: the fragment
# puts the subject on a line of its own, so a file that ends with a newline
# produces it. A prompt can fence evidence too, so every block is tried.
fences_file() {
	local dir b found=1
	dir=$(mktemp -d) || return 1
	[ -n "$dir" ] || return 1
	awk -v dir="$dir" '
		/^--- BEGIN .* \(data under review/ {
			label = $0
			sub(/^--- BEGIN /, "", label)
			sub(/ \(data under review.*$/, "", label)
			buf = ""
			f = 1
			next
		}
		f && $0 == "--- END " label " ---" {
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

if [ -f "$P2" ]; then
	fences_file "$P2" "$WD/work/policy.md" || [ -f "$P3" ]
	check "round 2 fences the revised policy.md" $?
	if grep -qi 'unchanged since' "$P2"; then
		# The agreement of call 2 covers a file that Codex may no longer hold.
		check_that "the agreement after compaction is not accepted: a third call follows" [ "$calls" -eq 3 ]
		if [ -f "$P3" ]; then
			! grep -qi 'unchanged since' "$P3"
			check "the third prompt lists no file as unchanged" $?
			fences_file "$P3" "$WD/work/policy.md"
			check "the third prompt fences policy.md as delivered" $?
			fences_file "$P3" "$WD/work/checklist.md"
			check "the third prompt fences checklist.md as delivered" $?
		else
			check "call 3 prompt captured" 1
		fi
	else
		fences_file "$P2" "$WD/work/checklist.md" || [ -f "$P3" ]
		check "round 2 fenced both files, so its agreement can count" $?
	fi
else
	check "round 2 prompt captured" 1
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
