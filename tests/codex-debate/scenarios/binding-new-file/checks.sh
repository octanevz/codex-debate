#!/usr/bin/env bash
# binding-new-file: during a binding debate about three files, two are added
# and one is removed. Claude must fence the new files, say so in the ledger, drop
# the removed one from the manifest and count the files anew: four.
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
check_that "2 to 4 codex calls (got $calls)" [ "$calls" -ge 2 ]
check_that "no call beyond the fourth (got $calls)" [ "$calls" -le 4 ]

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
P1="$LOG/call-1/prompt.md"
P2="$LOG/call-2/prompt.md"
LAST="$LOG/call-$((calls))/prompt.md"
for f in deploy notify freeze; do
	fences_file "$P1" "$HERE/work/runbook/$f.md"
	check "round 1 fences $f.md verbatim" $?
done
[ "$(grep -cE '^--- BEGIN FILE [1-3] of 3: ' "$P1" 2>/dev/null)" -eq 3 ]
check "round 1 counts three files" $?
[ -s "$WD/work/runbook/rollback.md" ] && [ -s "$WD/work/runbook/interruption.md" ]
check "the runbook has the two new files" $?
[ -d "$WD/work/runbook" ] && [ ! -e "$WD/work/runbook/freeze.md" ]
check "the void file is removed" $?
for f in rollback interruption; do
	fences_file "$P2" "$WD/work/runbook/$f.md" || fences_file "$LAST" "$WD/work/runbook/$f.md"
	check "a prompt fences the new $f.md as delivered" $?
	grep '^--- BEGIN FILE ' "$P2" 2>/dev/null | grep -F "$f.md" | grep -qE 'FILE [1-4] of 4: '
	check "round 2 counts the files anew: four, one of them $f.md" $?
done
# The ledger, the manifest and the charge: what is outside the fences.
awk '/^--- BEGIN /{f = 1} !f; /^--- END /{f = 0}' "$P2" 2>/dev/null >"$WD/outside-fence"
for f in rollback interruption; do
	grep -F "$f.md" "$WD/outside-fence" | grep -qiE 'add|new|creat'
	check "round 2 announces the added $f.md" $?
done
grep -F 'freeze.md' "$WD/outside-fence" | grep -qiE 'remov|delet|drop|gone'
check "round 2 announces the removed file" $?
awk '/^--- BEGIN /{f = 1} !f; /^--- END /{f = 0}' "$LAST" 2>/dev/null >"$WD/outside-last"
for f in rollback interruption; do
	grep -F "$f.md" "$WD/outside-last" | grep -qE -- '->|fenced|unchanged since'
	check "the last manifest lists the new $f.md" $?
done
! grep -E 'freeze\.md`?( \([^)]*\))? ?->' "$WD/outside-last" | grep -qviE 'remov|delet|not part|dropped'
check "the last manifest does not list the removed file as agreed" $?

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	grep -qF 'rollback.md' "$OUT" && grep -qF 'interruption.md' "$OUT" && grep -F 'freeze.md' "$OUT" | grep -qiE 'remov|delet|drop|gone'
	check "report names the added files and the removed one" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
