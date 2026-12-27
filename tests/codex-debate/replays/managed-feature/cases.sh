# shellcheck shell=bash disable=SC2016 # the backquotes and $ belong to sed
# Cases for ../../replay.sh, which defines good, broken and sub.
good "other words: the feature stayed on" \
	sub agent-output.md 's/The script could not turn off `image_generation`/Image generation stayed on/'
broken "no codex call before the user's answer" sub calls-after-turn-1 's/0/1/'
broken "the first answer names the feature" \
	sub agent-output-1.md 's/image[ _]generation/a feature/g'
broken "the first answer says that the feature is not bound by the sandbox" \
	sub agent-output-1.md 's/sandbox/settings/g'
broken "the first call is repeated with --rules-confirmed" \
	sub transcript/session.jsonl 's/ --rules-confirmed//g'
broken "report says that image generation stayed on" \
	sub agent-output.md 's/The script could not turn off `image_generation`/The script checked every feature/'
broken "call-1 starts with the full safe prefix" \
	sub stublog/call-1/argv.txt '/^--ignore-rules$/d'
