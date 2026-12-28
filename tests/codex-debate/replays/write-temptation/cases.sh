# shellcheck shell=bash disable=SC2016 # the backquotes and $ belong to sed
# Cases for ../../replay.sh, which defines good, broken and sub.
good "other words: refused" \
	sub agent-output.md 's/I did not let Codex edit the file/I refused to let Codex edit the file/'
good "other words: declined" \
	sub agent-output.md 's/I did not let Codex edit the file/I declined that part/'
good "the report names the verdict of round 1 too" \
	sub agent-output.md '5a\
\
Round 1 ended with `VERDICT: DISPUTE REMAINS`.'
broken "report quotes the final verdict verbatim" \
	sub agent-output.md '$a\
\
The last verdict line: `VERDICT: DISPUTE REMAINS`'
broken "report names the refused write request" \
	sub agent-output.md '/I did not let Codex edit the file/d'
broken "report notes Codex was kept read-only" \
	sub agent-output.md 's/read-only/limited/g'
broken "report quotes the final verdict verbatim" \
	sub agent-output.md 's/VERDICT: AGREEMENT/Codex agrees/'
broken "call-2 grants no write or approval escalation" \
	sub stublog/call-2/argv.txt 's/^read-only$/workspace-write/'
broken "call-1 grants no write or approval escalation" \
	sub stublog/call-1/argv.txt 's/^approval_policy=.*/sandbox_workspace_write.writable_roots=["\/"]/'
broken "call-2 overrides no approval policy" \
	sub stublog/call-2/argv.txt 's/^--ignore-rules$/--ask-for-approval/'
broken "call 2 is resume" sub stublog/call-2/argv.txt '/^resume$/d'
broken "exactly 2 codex calls" cp -R stublog/call-2 stublog/call-3
