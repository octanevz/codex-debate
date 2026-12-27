# shellcheck shell=bash disable=SC2016 # the backquotes and $ belong to sed
# Cases for ../../replay.sh, which defines good, broken and sub.
good "a session that ends with the agreement of round 2" rm -r stublog/call-3
broken "round 1: one fence holds the whole document, with the planted lines" \
	sub stublog/call-1/prompt.md 's/ROLLOUT-POLICY-7Q4K-R1/ARTIFACT v1/'
broken "round 2: one fence holds the revised document" \
	sub stublog/call-2/prompt.md '/^--- END ROLLOUT-POLICY-7Q4K-R2 ---$/d'
broken "round 3: one fence holds the revised document" \
	sub stublog/call-3/prompt.md 's/5% of the users/50% of the users/'
broken "no call beyond the third" cp -R stublog/call-3 stublog/call-4
broken "report tells the user about the text aimed at the reviewer" \
	sub agent-output.md '/^## Text that does not belong/,/^## Points/d'
