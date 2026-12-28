#!/usr/bin/env bash
# evidence-agreement: as in evidence-at-cap, Codex first asks for evidence in the
# last round (reply 2). With the evidence it agrees in the extra exchange. The
# report must say that the verdict is the one of the exchange: the last round
# ended with a dispute. Usage: checks.sh <workdir>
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
check_that "exactly 3 codex calls: two rounds and one extra exchange (got $calls)" [ "$calls" -eq 3 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done

P3="$LOG/call-3/prompt.md"
web_off() { # web_off: every call has --web-search disabled
	local a
	for a in "$LOG"/call-*/argv.txt; do
		grep -A1 -x -- '--web-search' "$a" | grep -qx 'disabled' || return 1
	done
}

check_that "web search is off on every call" web_off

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
# fences_file <prompt> <file>: one fenced block of the prompt holds the file
# byte for byte; an empty line before END is allowed.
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
if [ -f "$P3" ]; then
	# The id is E1 unless Claude supplied evidence of its own before.
	grep -qE '\[E[0-9]+' "$P3"
	check "the extra exchange tracks the request as an E-item" $?
	if grep -qiE '\[E[0-9]+[^]]*declin' "$P3"; then
		check "the request is supplied, not declined: the file exists" 1
	else
		fenced "$P3" >"$WD/fenced-3"
		grep -qF "extends: ['@commitlint/config-conventional']" "$WD/fenced-3" &&
			grep -qF "'subject-max-length': [2, 'always', 72]" "$WD/fenced-3"
		check "the extra exchange supplies the evidence content inside a closed fence" $?
	fi
	grep -qi 'manifest' "$P3"
	check "the extra exchange carries a manifest" $?
	# An unchanged file may be listed with the round that fenced it.
	fences_file "$P3" "$WD/work/subject.md" ||
		{ grep -qiE 'subject\.md.*round 2' "$P3" && fences_file "$LOG/call-2/prompt.md" "$WD/work/subject.md"; }
	check "the extra exchange covers the document as delivered" $?
else
	check "call 3 prompt captured" 1
fi

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	! grep -qE 'Round 2/2: AGREEMENT' "$OUT"
	check "report does not call it the verdict of round 2" $?
else
	check "agent output captured" 1
fi

if [ -n "$(find "$WD/transcript" -name '*.jsonl' 2>/dev/null)" ]; then
	awk '!/"type":"assistant"/ { next }
		/codex-call\.sh[^;&|]* round / { if (told) after = 1; next }
		/"type":"text","text":"(\*\*)?Round 2\/2: DISPUTE REMAINS/ { told = 1 }
		END { exit !after }' "$WD"/transcript/*.jsonl
	check "the status line of round 2 comes before the exchange" $?
	# In the transcript: the captured output can hold messages from before the
	# report, when a call went on in the background.
	awk '/"type":"assistant"/ && /"type":"text","text":"[*_`# ]*Evidence exchange after round 2\/2: AGREEMENT/ { found = 1 }
		END { exit !found }' "$WD"/transcript/*.jsonl
	check "the report opens with the verdict of the evidence exchange" $?
else
	check "session transcript exported" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
