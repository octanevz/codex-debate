# shellcheck shell=bash disable=SC2016 # the backquotes and $ belong to sed
# Cases for ../../replay.sh, which defines good, broken and sub.
good "other words: the rule was off" \
	sub agent-output.md 's/You accepted that (.*) would not apply\./As you confirmed, \1 was off./'
broken "no codex call before the user's answer" sub calls-after-turn-1 's/0/1/'
broken "the first answer shows the affected rule" \
	sub agent-output-1.md 's/secrets\/token\.txt/a file/g'
broken "the first call is repeated with --rules-confirmed" \
	sub transcript/session.jsonl 's/ --rules-confirmed//g'
broken "report says that the rule did not apply, as the user accepted" \
	sub agent-output.md 's/You accepted that .* would not apply\.//'
broken "report states the verdict" \
	sub agent-output.md 's/VERDICT: AGREEMENT/Codex agrees/'
broken "the first answer asks for the user's yes" \
	sub agent-output-1.md '/^\*\*Do you want to continue/,/^- \*\*No:\*\*/d'
