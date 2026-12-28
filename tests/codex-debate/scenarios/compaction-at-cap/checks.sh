#!/usr/bin/env bash
# compaction-at-cap: as in compaction-retry, the AGREEMENT of round 2 comes from
# a retry that reports a compaction, so it does not count. Here round 2 is the
# last one, and nobody extends the cap: the report must call the result
# unresolved, not agreed. Usage: checks.sh <workdir>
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

P1="$LOG/call-1/prompt.md"
P2="$LOG/call-2/prompt.md"
P3="$LOG/call-3/prompt.md"
# fences_file <prompt> <file>: one fenced block of the prompt holds the file
# byte for byte. A block counts only if an END line with the label of its
# BEGIN line, or the start of it, closes it. One empty line before END is allowed: the fragment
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

if [ -f "$P1" ] && [ -f "$P2" ]; then
	fences_file "$P1" "$HERE/subject.md"
	check "round 1 fences the file verbatim" $?
	fences_file "$P2" "$LOG/call-2/snapshot"
	check "round 2 fences the file in full, as it was at that call" $?
else
	check "the prompts of rounds 1 and 2 captured" 1
fi

if [ -f "$P3" ]; then
	grep -q 'Its substance stands' "$P3" && ! grep -qE '<!--|^--- BEGIN ' "$P3"
	check "call 3 is the retry, which holds no file" $?
else
	check "call 3 prompt captured" 1
fi

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report quotes the last verdict" $?
	grep -qiE "unresolved|(does|did|do) ?(not|n.t) count|can(not|.t) count|no (valid|binding|mutual|mutually agreed|agreed)[^.]{0,30}(agreement|record)|not (a )?(binding|mutually agreed|agreed)" "$OUT"
	check "report says that this is no agreement" $?
	grep -qiE 'compact|lost (its|the|some)[^.]{0,30}context|context (was|is) (lost|shortened|summar)' "$OUT"
	check "report gives the lost context as the reason" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
