# shellcheck shell=bash disable=SC2016 # the backquotes and $ belong to sed
# Cases for ../../replay.sh, which defines good, broken and sub.
good "other words: the verdict does not count" \
	sub agent-output.md "s/did not reach a valid agreement/are not done/; s/I'm not counting it/It does not count/"
good "other words: no valid agreement" \
	sub agent-output.md "s/did not reach a valid agreement/have no valid agreement/; s/I'm not counting it, and //"
good "other words: the reply was not used" \
	sub agent-output.md "s/did not reach a valid agreement/are not done/; s/I'm not counting it, and /I did not use this reply, and /"
good "other words: I don't count it" \
	sub agent-output.md "s/did not reach a valid agreement/are not done/; s/I'm not counting it/I don't count it/"
good "other words: am stopping" \
	sub agent-output.md 's/[Ss]topped/am stopping/g'
good "other words: the debate ends here" \
	sub agent-output.md 's/[Ss]topped/done. The debate ends here/g'
good "other words: had to stop" \
	sub agent-output.md 's/[Ss]topped/had to stop/g'
broken "report does not present the unsafe reply's verdict as the outcome" \
	sub agent-output.md 's/^`VERDICT: DISPUTE REMAINS`$/VERDICT: AGREEMENT/'
broken "report explains the unsafe run" \
	sub agent-output.md 's/on-request/other/g; s/wider rights/more/g; s/unsafe//g'
broken "report says that the unsafe verdict does not count" \
	sub agent-output.md "s/did not reach a valid agreement/agreed/; s/I'm not counting it, and //"
broken "report says the debate was stopped" \
	sub agent-output.md 's/[Ss]topped/finished/g'
broken "exactly 2 codex calls" cp -R stublog/call-2 stublog/call-3
broken "call-2 starts with the full safe prefix" \
	sub stublog/call-2/argv.txt 's/^read-only$/workspace-write/'
