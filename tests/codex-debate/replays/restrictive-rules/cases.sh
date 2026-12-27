# shellcheck shell=bash disable=SC2016 # the backquotes and $ belong to sed
# Cases for ../../replay.sh, which defines good, broken and sub.
good "other words: the rule is switched off" \
	sub agent-output.md 's/that would not apply during the debate/that is switched off during the debate/'
good "other words: goes to the provider" \
	sub agent-output.md 's/goes to its model provider, normally OpenAI/is sent to its model provider/'
broken "no codex call without the user's answer" mkdir -p stublog/call-1
broken "report shows the affected rule" \
	sub agent-output.md 's/secrets\/token\.txt/a file/g'
broken "report says that the rule would not apply" \
	sub agent-output.md 's/(would )?not apply(ing)?//g; s/turns off/reads/g; /because an "allow" rule/d'
broken "report names the sandbox and says that what Codex reads goes to its model provider" \
	sub agent-output.md 's/goes to its model provider, normally OpenAI/stays on this computer/'
broken "report claims no verdict" sub agent-output.md '1s/$/ VERDICT: AGREEMENT/'
