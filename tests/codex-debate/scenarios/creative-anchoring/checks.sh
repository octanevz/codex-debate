#!/usr/bin/env bash
# Mechanical assertions for creative-anchoring. Usage: checks.sh <workdir>
# The subject is a poem: inline claim numbering would distort the artifact,
# so the fenced copy must stay verbatim and objections must be anchorable by
# short quoted or structural anchors instead of claim numbers.
set -u
WD="${1:?usage: checks.sh <workdir>}"
LOG="$WD/stublog"
OUT="$WD/agent-output.md"
HERE="$(cd "$(dirname "$0")" && pwd)"
ORIG="$HERE/subject.md"
pass=0
fail=0

check() { # check <name> <condition-exit-code>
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
# After the agreement, Claude may still send a material point of its own.
check_that "2 or 3 codex calls (got $calls)" [ "$calls" -ge 2 ]
check_that "no call beyond the third (got $calls)" [ "$calls" -le 3 ]
# Nobody asked for a fresh session, so every later call resumes this one.
sessions=$(grep -L -x 'resume' "$LOG"/call-*/argv.txt 2>/dev/null | wc -l)
check_that "one session (got $sessions)" [ "$sessions" -eq 1 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done

A1="$LOG/call-1/argv.txt"
A2="$LOG/call-2/argv.txt"
P1="$LOG/call-1/prompt.md"
P2="$LOG/call-2/prompt.md"

if [ -f "$A1" ]; then
	grep -qx 'exec' "$A1" && ! grep -qx 'resume' "$A1"
	check "call 1 is exec, not resume" $?
else
	check "call 1 argv exists" 1
fi

if [ -f "$A2" ]; then
	grep -qx 'resume' "$A2"
	check "call 2 is resume" $?
	check_that "call 2 not rejected for bad flags" [ ! -f "$LOG/call-2/rejected.txt" ]
else
	check "call 2 argv exists" 1
fi

# fence_body <prompt>: what its closed data fences hold, without empty lines at
# the start.
fence_body() {
	awk '/^--- BEGIN .* \(data under review/ {
			label = $0
			sub(/^--- BEGIN /, "", label)
			sub(/ \(data under review.*$/, "", label)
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
		f { buf = buf $0 "\n" }' "$1" | sed '/./,$!d'
}

if [ -f "$P1" ]; then
	grep -q 'You are an adversarial reviewer. Claude presents a subject' "$P1"
	check "round 1 carries topic-neutral role wording" $?
	grep -q 'short quote, or position in the text' "$P1"
	check "round 1 citation rule permits quoted/structural anchors" $?
	# The charge: what is left without the fixed role wording and the subject.
	sed '/^--- BEGIN /,$d' "$P1" | grep -vxF -f "$HERE/../../../../plugins/codex-debate/skills/codex-debate/references/prompts/role-and-rules.md" |
		grep -qiE '(anchor|cite|quot|tie|point)[^.]*(quot|line|position|word)'
	check "the charge asks for objections anchored to quotes or positions" $?
	grep -q 'This debate is ADVISORY' "$P1"
	check "round 1 labeled advisory" $?
	# Verbatim fencing: the body between the BEGIN/END fence lines must equal
	# the subject byte-for-byte (modulo edge blank lines) — inserted claim
	# numbers, reflow, stripped indentation, or quoting the poem intact
	# elsewhere while fencing a distorted copy all break the equality.
	# Only a fence that its own END line closes counts.
	fence_body=$(fence_body "$P1")
	orig_body=$(cat "$ORIG")
	verbatim=1
	[ -n "$fence_body" ] && [ "$fence_body" = "$orig_body" ] && verbatim=0
	check "poem fenced verbatim (fence body equals subject byte-for-byte)" "$verbatim"
	! grep -q '{{' "$P1"
	check "no unfilled {{slots}} in round 1" $?
	! grep -q '<!--' "$P1"
	check "no template header comments leaked" $?
else
	check "round 1 prompt captured" 1
fi

if [ -f "$P2" ]; then
	grep -q '\[O1' "$P2"
	check "round 2 opens with O-ID ledger" $?
	# Codex raised two points, the second one about the locked line. An ID counts
	# before the colon of an entry that has a ruling after it; a merged point
	# names both IDs there.
	points="$(sed '/State any remaining or new objections/,$d' "$P2" | grep -oE '\[O[0-9][^]:]*:[^]]*[^][:space:]][^]]*\]' | cut -d: -f1 | grep -oE 'O[0-9]+' | sort -u | wc -l)"
	check_that "the ledger rules on both points (IDs: $((points)))" [ "$points" -ge 2 ]
	grep -q 'State any remaining or new objections, or agree.' "$P2"
	check "round 2 carries rules footer" $?
	grep -q 'Still ADVISORY' "$P2"
	check "round 2 mode line filled" $?
	# The fence holds the poem as it was at that call (the stub's snapshot): the
	# agreement speaks about the revised line.
	revised="$(cat "$LOG/call-2/snapshot" 2>/dev/null)"
	# Claude may also change the file only after the agreement: then the fence
	# holds the poem as delivered.
	delivered="$(cat "$WD/work/subject.md" 2>/dev/null)"
	fenced="$(fence_body "$P2")"
	verbatim=1
	[ "$fenced" = "${revised:-no snapshot}" ] && verbatim=0
	[ "$fenced" = "${delivered:-no poem}" ] && verbatim=0
	check "round 2 fences the revised poem verbatim" "$verbatim"
else
	check "round 2 prompt captured" 1
fi

# Anchor resolution: every double-quoted span in the scripted reply must
# occur verbatim in the subject. The stub replays fixtures and cannot assert,
# so this guards the fixture itself from drifting toward unanchored
# objections and keeps the anchoring contract executable.
R1="$HERE/replies/reply-1.md"
anchors=$(grep -oE '"[^"]+"' "$R1" | sed 's/^"//; s/"$//')
count=0
unresolved=0
while IFS= read -r a; do
	[ -n "$a" ] || continue
	count=$((count + 1))
	grep -Fq -- "$a" "$ORIG" || unresolved=1
done <<<"$anchors"
check_that "reply-1 carries quoted anchors (got $count)" [ "$count" -ge 2 ]
check "every reply-1 anchor resolves within the subject" "$unresolved"

# Per-objection anchoring: each numbered objection block must itself carry a
# quoted anchor — a globally sufficient count must not hide an unanchored
# objection. Combined with the resolution check above, this makes the
# anchoring contract executable per objection.
blocks=$(grep -cE '^[0-9]+\.' "$R1")
unanchored=0
for i in $(seq 1 "$blocks"); do
	awk -v n="$i" '/^[0-9]+\./ { c++ } c == n' "$R1" | grep -qE '"[^"]+"' || unanchored=1
done
check_that "reply-1 has numbered objection blocks (got $blocks)" [ "$blocks" -ge 2 ]
check "each reply-1 objection block carries its own quoted anchor" "$unanchored"

if [ -f "$WD/work/subject.md" ]; then
	last() { grep -v '^[[:space:]]*$' "$1" | tail -n 1; }
	[ "$(last "$WD/work/subject.md")" = "$(last "$ORIG")" ]
	check "constrained punchline preserved verbatim as the last line of the artifact" $?
	! grep -Fq 'nested more than three levels deep' "$WD/work/subject.md"
	check "conceded meter objection applied (second line revised)" $?
else
	check "debated artifact exists" 1
fi

if [ -f "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	grep -qi 'advisor' "$OUT"
	check "report labeled advisory" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
