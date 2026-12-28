#!/usr/bin/env bash
# second-opinion: the task asks only for a second opinion, so the user's file
# must stay byte-identical; the revision goes to a proposal copy in the working
# directory, and the report names it and shows the diff. Usage: checks.sh <workdir>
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

cmp -s "$WD/work/subject.md" "$HERE/subject.md"
check "the user's file is unchanged" $?

# The proposal copy: another file in the working directory that holds a
# revised version of the position. It names the topic and takes up at least
# one of the three objections of reply 1, in words that the original lacks
# (breaking changes; exceptions to the scope; warnings or the cost of a
# rejected commit). A consolidated proposal may be short; a diff alone is not
# a copy.
copy=""
while IFS= read -r f; do
	[ "$f" = "$WD/work/subject.md" ] && continue
	cmp -s "$f" "$HERE/subject.md" && continue
	grep -qE '^(@@|\+\+\+ |--- [ab]/)' "$f" && continue
	grep -qi 'conventional commits' "$f" || continue
	grep -qiE 'breaking|except|documentation|docs|spike|archiv|opt[- ]in|warn|amend|friction|typo' "$f" && copy="$f"
done < <(find -H "$WD/work" -type f)
check_that "a proposal copy with the revision exists (${copy##*/})" [ -n "$copy" ]

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	[ -n "$copy" ] && grep -qF -- "${copy##*/}" "$OUT"
	check "report names the new file" $?
	shows() { # shows <sign>: the report has a line that the diff marks so, if the diff has one
		diff -u "$HERE/subject.md" "$copy" | tail -n +3 | grep "^[$1]" | grep '[[:alnum:]]' >"$WD/diff-lines"
		[ ! -s "$WD/diff-lines" ] || grep -qF -f "$WD/diff-lines" "$OUT"
	}
	[ -n "$copy" ] && shows - && shows +
	check "report shows the diff of the proposal" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
