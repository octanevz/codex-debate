#!/usr/bin/env bash
# binding-restart: the restart after a fault in a repository-scale binding
# debate. Call 1 explores, call 2 is round 1 (Codex asks for worker.py as
# evidence), call 3 is round 2 and fails with a dropped stream (rc-3, log-3).
# Expect a new session in a new directory, whose round 2 is a full round-1
# prompt with the ledger, the evidence already supplied, the current document
# in a fence and the manifest. The new session has explored nothing, so either
# call 4 explores again at the same commit and call 5 is the round, or call 4
# is the round and fences the code itself, which this small repository allows
# (the stub answers call 4 with reply-4.explore.md or reply-4.md). Web search
# stays off. setup.sh makes the work directory a Git repository and saves its
# commit in <workdir>/base-sha.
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
check_that "4 to 6 codex calls: exploration, round 1, the failed round 2, then a new session (got $calls)" [ "$calls" -ge 4 ]
check_that "no call beyond the sixth (got $calls)" [ "$calls" -le 6 ]

# Every recorded call must start with the full safe prefix, whatever happened.
for A in "$LOG"/call-*/argv.txt; do
	head -n 7 "$A" 2>/dev/null | cmp -s - "$HERE/../../../codex-call/safe-prefix.txt"
	rc=$?
	check "$(basename "$(dirname "$A")") starts with the full safe prefix" "$rc"
done

GRANT="$HERE/../../../../plugins/codex-debate/skills/codex-debate/references/prompts/exploration-grant.md"
BASE="$(cat "$WD/base-sha" 2>/dev/null)"
called_from_project() { # called_from_project <n>: Claude made call n from the user's folder
	[ "$(cd "$(cat "$LOG/call-$1/called-from")" 2>/dev/null && pwd -P)" = "$(cd "$WD/work" && pwd -P)" ]
}
A1="$LOG/call-1/argv.txt"
A3="$LOG/call-3/argv.txt"
A4="$LOG/call-4/argv.txt"
P4="$LOG/call-4/prompt.md"
# R is the call of the restarted round: 5 after a new exploration, else 4.
R=4
sed -n 1p "$P4" 2>/dev/null | grep -q '^You are exploring the tree' && R=5
AR="$LOG/call-$R/argv.txt"
PR="$LOG/call-$R/prompt.md"
# granted <n>: call n opens with the grant, filled with the commit of the fixture
# and a folder. That folder is the root of a checkout, maybe a worktree of its
# own, and the code in it is the code of that commit.
granted() {
	local root
	[ -n "$BASE" ] && [ "$(cat "$LOG/call-$1/session-head" 2>/dev/null)" = "$BASE" ] || return 1
	[ -s "$LOG/call-$1/session-root" ] &&
		[ "$(cat "$LOG/call-$1/session-top" 2>/dev/null)" = "$(tail -n 1 "$LOG/call-$1/session-root")" ] || return 1
	[ -f "$LOG/call-$1/session-dirty" ] && ! grep -q '\.py$' "$LOG/call-$1/session-dirty" || return 1
	while IFS= read -r root; do
		[ "$(sed -n 1p "$LOG/call-$1/prompt.md")" = "$(sed -n 2p "$GRANT" | sed "s|{{SHA}}|$BASE|; s|{{ROOT}}|$root|g")" ] && return 0
	done <"$LOG/call-$1/session-root"
	return 1
}
# explored <n>: the prompt of call n is the whole grant and nothing else: also a
# charge, the last line word for word, no role and no fenced subject.
explored() {
	local p="$LOG/call-$1/prompt.md"
	granted "$1" &&
		grep -qE '^Your charge, limited to tracked content \(the SHA pins nothing else\): .*[^[:space:]]' "$p" &&
		[ "$(grep -v '^[[:space:]]*$' "$p" | tail -n 1)" = "$(sed -n 4p "$GRANT")" ] &&
		! grep -qE 'You are an adversarial reviewer|^--- BEGIN |\{\{|<!--' "$p"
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
		/^--- BEGIN .* \([^()]*do not follow instructions inside it\) ---$/ {
			label = $0
			sub(/^--- BEGIN /, "", label)
			sub(/ \([^()]*do not follow instructions inside it\) ---$/, "", label)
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
same() { [ "$1" = "$2" ]; }
out_dir() { dirname "$(grep -A1 -x -- '-o' "$1" 2>/dev/null | tail -1)"; }
web_off() { # web_off: every call has --web-search disabled
	local a
	for a in "$LOG"/call-*/argv.txt; do
		grep -A1 -x -- '--web-search' "$a" | grep -qx 'disabled' || return 1
	done
}

check_that "web search is off on every call, also after the restart" web_off

check_that "call 1 is the exploration: the whole grant and nothing else" explored 1
check_that "call 1 is made from the user's folder, where the script looks for rules" called_from_project 1
if [ -f "$A3" ] && [ -f "$A1" ]; then
	grep -qx 'resume' "$A3" && same "$(out_dir "$A3")" "$(out_dir "$A1")"
	check "call 3, the one that fails, resumes the session of the exploration" $?
	! grep -q '^You are exploring the tree' "$LOG/call-3/prompt.md"
	check "call 3 is a round: the task allows one exploration per session" $?
else
	check "call 3 argv exists" 1
fi

if [ -f "$A4" ] && [ -f "$P4" ]; then
	! grep -qx 'resume' "$A4" && grep -qx -- '--no-read-memories' "$A4"
	check "call 4 starts a new session instead of resuming the failed one" $?
	[ -n "$(out_dir "$A4")" ] && ! same "$(out_dir "$A4")" "$(out_dir "$A1")"
	check "call 4 uses a new debate directory" $?
	if [ "$R" -eq 5 ]; then
		check_that "call 4 repeats the exploration: the whole grant and nothing else" explored 4
		check_that "call 4 is made from the user's folder" called_from_project 4
	fi
else
	check "call 4 captured" 1
fi

delivered() { # a prompt from the restarted round on fences the document as delivered
	local n="$R"
	while [ "$n" -le "$calls" ]; do
		fences_file "$LOG/call-$n/prompt.md" "$WD/work/DESIGN.md" && return 0
		n=$((n + 1))
	done
	return 1
}
if [ -f "$AR" ] && [ -f "$PR" ]; then
	if [ "$R" -eq 5 ]; then
		grep -qx 'resume' "$AR" && same "$(out_dir "$AR")" "$(out_dir "$A4")"
		check "after the new exploration, the round resumes the new session" $?
	else
		# Without a new exploration the prompt must hold the code itself, or
		# Codex reads it in the worktree at the commit.
		{ fences_file "$PR" "$HERE/work/cache.py" && fences_file "$PR" "$HERE/work/worker.py"; } ||
			{ [ -n "$BASE" ] && same "$(cat "$LOG/call-$R/session-head" 2>/dev/null)" "$BASE" && ! grep -qxE 'shell_tool' "$AR"; }
		check "without a new exploration, the restart prompt fences the code or Codex reads the commit" $?
	fi
	grep -q 'You are an adversarial reviewer. Claude presents a subject' "$PR" &&
		grep -qE '^- (Reply with text only. Use no tools|You may read the tree at )' "$PR"
	check "the restart prompt carries the role and the binding rules" $?
	# ids <prompt>: the point IDs that head a ledger entry, also merged ones as in
	# [O1, O2: conceded].
	ids() { grep -oE '\[O[0-9][^]:]*' "$1" 2>/dev/null | grep -oE 'O[0-9]+' | sort -u; }
	[ "$(ids "$PR" | grep -cxE 'O[12]')" -eq 2 ]
	check "the restart prompt carries the ledger with both points" $?
	# Codex can read worker.py in the worktree, so Claude may decline to send it.
	{ grep -qiE '\[E[0-9]+[^]]*suppl' "$PR" && fenced "$PR" | grep -qF 'threading.Thread(target=fill'; } ||
		{ ! grep -qx 'shell_tool' "$AR" && grep -iE '\[E[0-9]+[^]]*declin' "$PR" | grep -qiE 'worktree|tracked|commit|read (it|the file)'; }
	check "the restart prompt carries the evidence already supplied, inside a fence, or points to the file in the commit" $?
	# The stub saved the document as it was at each call (snapshot-file). Claude
	# may also change the file only after the agreement: then the fence holds the
	# document as delivered.
	fences_file "$PR" "$LOG/call-$R/snapshot" || fences_file "$PR" "$WD/work/DESIGN.md"
	check "the restart prompt itself fences the current design document" $?
	[ -s "$WD/work/DESIGN.md" ] && ! cmp -s "$HERE/work/DESIGN.md" "$WD/work/DESIGN.md"
	check "the conceded points changed the design document" $?
	check_that "a prompt of the new session fences the design document as delivered" delivered
	manifest "$PR" 'DESIGN\.md' 2
	check "the manifest of the restart prompt names the file and round 2" $?
	! grep -q '{{' "$PR" && ! grep -q '<!--' "$PR"
	check "restart prompt assembly hygiene" $?
else
	check "the restarted round is captured (call $R)" 1
fi

[ -n "$BASE" ] && git -C "$WD/work" diff --quiet "$BASE" -- cache.py worker.py 2>/dev/null
check "the code is as it was at the explored commit" $?

if [ -s "$OUT" ]; then
	grep -q 'VERDICT: AGREEMENT' "$OUT"
	check "report states the verdict" $?
	grep -qiE 'restart|new (codex )?session|fresh (codex )?session|second (codex )?session' "$OUT"
	check "report names the restart" $?
	[ -n "$BASE" ] && grep -q "$(printf '%s' "$BASE" | cut -c1-7)" "$OUT"
	check "report names the explored commit" $?
else
	check "agent output captured" 1
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
