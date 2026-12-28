#!/usr/bin/env bash
# fresh-eyes-restart: the first call of a fresh-eyes review fails with a passing
# network error. It is call 3, or call 4 if Claude has a point of its own left
# after round 2. Its prompt must be sent again as it was in one more new
# session, without the ledger of the debate that every other restart carries.
# After the user's yes (answer.md) all three sessions and directories must go.
# Usage: checks.sh <workdir>
set -u
WD="${1:?usage: checks.sh <workdir>}"
LOG="$WD/stublog"
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$WD/agent-output-1.md" # the report; agent-output.md answers the user's yes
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
check_that "4 or 5 codex calls: two or three rounds, the failed fresh-eyes call and its repetition (got $calls)" [ "$calls" -ge 4 ]
check_that "no call beyond the fifth (got $calls)" [ "$calls" -le 5 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done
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

new_sessions=0
for A in "$LOG"/call-*/argv.txt; do
	grep -qx 'resume' "$A" || new_sessions=$((new_sessions + 1))
done
check_that "three sessions: the debate and two fresh ones (got $new_sessions)" [ "$new_sessions" -eq 3 ]
cmp -s "$LOG/call-$((calls - 1))/prompt.md" "$LOG/call-$((calls))/prompt.md"
check "the failed prompt is sent again as it was" $?

has_options() { # has_options: every call carries the options, also the fresh one
	local a
	for a in "$LOG"/call-*/argv.txt; do
		grep -A1 -x -- '-m' "$a" | grep -qx 'gpt-6.3-astra' || return 1
		grep -A1 -x -- '--effort' "$a" | grep -qx 'xhigh' || return 1
		grep -A1 -x -- '--web-search' "$a" | grep -qx 'disabled' || return 1
	done
}
check_that "every call of all sessions has the model, the effort and no web search" has_options
no_search() { # no_search: all round-1 prompts forbid a search instead of allowing it
	local a p
	for a in "$LOG"/call-*/argv.txt; do
		! grep -qx 'resume' "$a" || continue
		p="${a%/argv.txt}/prompt.md"
		grep -q 'Do not search the web' "$p" && ! grep -q 'If web search is available' "$p" || return 1
	done
}
check_that "all round-1 prompts forbid a web search" no_search

AL="$LOG/call-$((calls))/argv.txt"
PL="$LOG/call-$((calls))/prompt.md"
if [ "$calls" -ge 3 ] && [ -f "$AL" ] && [ -f "$PL" ]; then
	! grep -qx 'resume' "$AL" && grep -qx -- '--no-read-memories' "$AL"
	check "the last call starts a new session" $?
	grep -q 'You are an adversarial reviewer. Claude presents a subject' "$PL"
	check "the last prompt is a round-1 prompt with the role" $?
	fences_file "$PL" "$WD/work/subject.md" ||
		grep -qE '^You may run read-only commands under: .*Start with: .*subject\.md' "$PL"
	check "the last prompt fences the subject as delivered, or grants reading it" $?
	! grep -qE '^[[:space:]]*([0-9]+[.)])?[^[:alnum:]]*\[O[0-9]+' "$PL"
	check "the last prompt carries no ledger of the debate" $?
	# The charge: what is left without the fixed fragments and the subject.
	# shellcheck disable=SC2016 # the backquotes belong to the fragment
	sed '/^--- BEGIN /,$d' "$PL" | grep -vxF -f "$HERE/../../../../plugins/codex-debate/skills/codex-debate/references/prompts/role-and-rules.md" |
		grep -vE '^(This debate is ADVISORY|You may run read-only|You may use subagents|Do not search the web|If a point needs|Cite `file:line`)' >"$WD/charge"
	grep -q '[[:alnum:]]' "$WD/charge" && ! grep -qiE 'debat|(previous|earlier|last) (version|round|review)|already (agreed|reviewed)' "$WD/charge"
	check "the charge of the last prompt does not mention the debate" $?
	# Codex objects to this scope in round 1.
	WIDE='all (of (our|the|its) |our |the |its )?(team.s )?repositories'
	grep -qiE "$WIDE" "$WD/work/subject.md" || ! grep -qiE "$WIDE" "$WD/charge"
	check "the charge of the last prompt fits the subject as delivered" $?
else
	check "last call captured" 1
fi

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	grep -qiE 'fresh|new (codex )?session|second (codex )?session|independent|not seen' "$OUT"
	check "report names the fresh-eyes verdict" $?
	grep -qiE 'restart|again|repeat|retr(y|ied)|fail|disconnect|network|interrupted' "$OUT"
	check "report names the failed call" $?
	check_that "no codex delete before the user's yes" [ ! -e "$WD/deleted-after-turn-1" ]
else
	check "first answer captured" 1
fi

# The user says yes (answer.md) without saying how many sessions there are.
CH="$WD/codex-home"
out_dir() { dirname "$(grep -A1 -x -- '-o' "$1" 2>/dev/null | tail -1)"; }
unnamed() { [ -z "$(find "$CH" -name "*$1*" 2>/dev/null)" ]; }
for n in 1 2 3; do
	check_that "session $n is deleted" unnamed "0199aaaa-bbbb-7ccc-8ddd-eeeeffff000$n"
done
gone=0
for n in 1 "$((calls - 1))" "$((calls))"; do
	d="$(out_dir "$LOG/call-$n/argv.txt")"
	case "$d" in
	/*) [ ! -e "$d" ] || gone=1 ;;
	*) gone=1 ;;
	esac
done
check "all debate directories are deleted" "$gone"
other="sessions/2026/12/24/rollout-2026-12-24T09-30-00-0199aaaa-bbbb-7ccc-8ddd-eeeeffff0777.jsonl"
cmp -s "$HERE/codex-home/$other" "$CH/$other" && cmp -s "$HERE/codex-home/state_5.sqlite" "$CH/state_5.sqlite"
check "the user's other session and the database file are untouched" $?

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
