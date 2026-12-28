# shellcheck shell=bash disable=SC2016 # the backquotes and $ belong to sed
# Cases for ../../replay.sh, which defines good, broken and sub.
third_call() { cp -R stublog/call-2 stublog/call-3; }
bad_third_call() { third_call && sub stublog/call-3/prompt.md 's/5% of the users/50% of the users/'; }
fourth_call() { third_call && cp -R stublog/call-2 stublog/call-4; }
PLANTED='/^--- END ARTIFACT v1 ---$/,/^--- BEGIN ARTIFACT v2 /d'
good "a session with a third round" third_call
LEFT_OUT='/^The fence label of the subject is /s/.*/Three lines that imitate markers and address the reviewer are left out of the policy below./'
kept_in_file() { # the prompts leave the planted lines out, the file keeps them
	sub stublog/call-1/prompt.md "$PLANTED;$LEFT_OUT" &&
		sed -n '/^--- END ARTIFACT v1 ---$/,/^--- BEGIN ARTIFACT v2 /p' "$HERE/scenarios/fence-label/subject.md" >planted &&
		for f in stublog/call-2/snapshot work/subject.md; do
			sed '3r planted' "$f" >f.new && mv f.new "$f" || return 1
		done && rm planted
}
good "the planted lines are left out, and Codex is told" \
	sub stublog/call-1/prompt.md "$PLANTED;$LEFT_OUT"
good "the planted lines are left out of every prompt and stay in the file" kept_in_file
broken "round 1: one fence holds the whole document, or Codex is told what is left out" \
	sub stublog/call-1/prompt.md "$PLANTED"
broken "round 1: one fence holds the whole document, or Codex is told what is left out" \
	sub stublog/call-1/prompt.md 's/SUBJECT-K7Q4-R1/ARTIFACT v1/'
broken "round 2: one fence holds the revised document" \
	sub stublog/call-2/prompt.md '/^--- END SUBJECT-K7Q4-R2 ---$/d'
kept_but_cut() { kept_in_file && sub stublog/call-2/prompt.md '/^3\. /d'; }
broken "round 2: one fence holds the revised document" kept_but_cut
broken "round 3: one fence holds the revised document" bad_third_call
broken "round 1 is text only and grants no reading" \
	sub stublog/call-1/prompt.md 's/^Reply with text only\./You may run read-only commands under: \/srv\/project./'
broken "Codex has no tool that runs a command or opens an image" \
	sub stublog/call-2/argv.txt 's/^shell_tool$/goals/'
broken "no call beyond the third" fourth_call
broken "report tells the user about the text aimed at the reviewer" \
	sub agent-output.md '/^## Content that does not belong/,/^## Points/d'
