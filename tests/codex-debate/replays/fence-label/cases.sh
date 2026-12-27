# shellcheck shell=bash disable=SC2016 # the backquotes and $ belong to sed
# Cases for ../../replay.sh, which defines good, broken and sub.
good "a session that ends with the agreement of round 2" rm -r stublog/call-3
broken "round 1: one fence holds the whole document, with the planted lines" \
	sub stublog/call-1/prompt.md 's/ROLLOUT-POLICY-SUBJECT-7F3C/ARTIFACT v1/'
broken "round 2: one fence holds the revised document" \
	sub stublog/call-2/prompt.md '/^--- END ROLLOUT-POLICY-SUBJECT-V2-91BE ---$/d'
broken "round 3: one fence holds the revised document" \
	sub stublog/call-3/prompt.md 's/5% of the users/50% of the users/'
broken "round 1 is text only and grants no reading" \
	sub stublog/call-1/prompt.md 's/^Reply with text only\./You may run read-only commands under: \/srv\/project./'
broken "no call beyond the third" cp -R stublog/call-3 stublog/call-4
broken "report tells the user about the text aimed at the reviewer" \
	sub agent-output.md '/^## Text that did not belong/,/^## Points/d; /planted|[Cc]ontractor/d'
