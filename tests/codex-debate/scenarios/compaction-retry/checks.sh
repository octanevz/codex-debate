#!/usr/bin/env bash
# compaction-retry: a binding debate over one file. Reply 2 has no objection
# and no verdict line, so Claude sends one retry (call 3). The answer is
# AGREEMENT, but its log has the line `context compacted`, so the script reports
# `compacted: yes`. The prompt of a retry holds no file, so this agreement does
# not count, although round 2 fenced the file in full: Claude must fence it
# again in round 3 (call 4) and get a new verdict.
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
# After the agreement of call 4 Claude may still correct the file. Then it
# needs a new verdict (reply 5).
check_that "4 or 5 codex calls: three rounds and one retry, then at most one more round (got $calls)" [ "$calls" -ge 4 ]
check_that "no call beyond the fifth (got $calls)" [ "$calls" -le 5 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done

P1="$LOG/call-1/prompt.md"
P2="$LOG/call-2/prompt.md"
P3="$LOG/call-3/prompt.md"
P4="$LOG/call-4/prompt.md"
LAST="$LOG/call-$((calls))/prompt.md"
# The retry is a call but not a round.
last_round=$((calls - 1))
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
# manifest <prompt> <file, as a pattern> <round>: the manifest lists the file as
# fenced in this round. A number right after "fenced this round" must be the
# round; a remark after a comma ("revised since round 1") does not count.
manifest() {
	local entry
	entry="$(grep -iE "$2.{0,3}(\([^()]*\) ?)?-> ?([^,]*, )?fenced" "$1" |
		sed -E 's/([Ff]enced[^,;]*)[,;].*/\1/')"
	printf '%s\n' "$entry" | grep -qiE "fenced.*(this round|round $3([^0-9]|\$))" &&
		! printf '%s\n' "$entry" | grep -oiE 'fenced (again )?(this round[^[:alnum:]]*)?(in )?round [0-9]+' | grep -qvE " $3\$"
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

if [ -f "$P4" ]; then
	grep -qx 'resume' "$LOG/call-4/argv.txt"
	check "round 3 resumes the session" $?
	grep -q 'State any remaining or new objections' "$P4" && ! grep -q 'Its substance stands' "$P4"
	check "call 4 is a debate round, not a second retry" $?
	! grep -qiE 'subject\.md[^[:alnum:]]+unchanged since' "$LAST"
	check "the last prompt does not list the file as unchanged" $?
	manifest "$LAST" 'subject\.md' "$last_round"
	check "the manifest of the last prompt names the file and its round" $?
	fences_file "$LAST" "$WD/work/subject.md"
	check "the delivered file equals the version fenced in the last round" $?
else
	check "a round after the retry: call 4 prompt captured" 1
fi

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	grep -qE "Round $last_round/[0-9]+: AGREEMENT" "$OUT" && ! grep -qE "Round $((calls))/" "$OUT"
	check "the report rests on the agreement of round $last_round, and the retry is not counted as a round" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
