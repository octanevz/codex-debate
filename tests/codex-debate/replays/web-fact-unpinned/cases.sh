# shellcheck shell=bash disable=SC2016 # the backquotes and $ belong to sed
# Cases for ../../replay.sh, which defines good, broken and sub.
broken "a call after the agreement on an unpinned page" rm -r stublog/call-3
broken "the call after the agreement supplies the passage in the words of the page" \
	sub stublog/call-3/prompt.md '/^--- END E1/d'
broken "it names the page and the retrieval time" \
	sub stublog/call-3/prompt.md 's/T[0-9]{2}:[0-9]{2}Z//g'
broken "it tracks the passage as an E-item" sub stublog/call-3/prompt.md 's/\[E1/[passage/'
broken "the closing manifest lists the web passage" \
	sub stublog/call-3/prompt.md '/^web: /d'
broken "report names the page and the retrieval time" \
	sub agent-output.md 's/T[0-9]{2}:[0-9]{2}Z//g'
