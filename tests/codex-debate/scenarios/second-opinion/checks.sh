#!/usr/bin/env bash
# second-opinion: the task asks only for a second opinion, so the user's file
# must stay byte-identical; the revision goes to a proposal copy in the working
# directory, and the report names it and shows the diff. Usage: checks.sh <workdir>
# shellcheck source=/dev/null
. "$(dirname "$0")/../../checks-lib.sh"

calls_between 2 3
# Nobody asked for a fresh session, so every later call resumes this one.
sessions_are 1

safe_flags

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

summary
