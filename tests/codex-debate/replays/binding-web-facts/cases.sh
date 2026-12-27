# shellcheck shell=bash disable=SC2016 # the backquotes and $ belong to sed
# Cases for ../../replay.sh, which defines good, broken and sub.
good "other words: the second page cannot be opened" \
	sub agent-output.md 's/could not be confirmed/could not be opened/g'
broken "web search is on in every call" \
	sub stublog/call-2/argv.txt 's/^live$/disabled/'
broken "round 1 allows web search and no other tool" \
	sub stublog/call-1/prompt.md 's/Use no tools/Use any tool/'
broken "round 1 or 2 supplies the passage in the words of the page" \
	sub stublog/call-2/prompt.md 's/can be used as/may serve as/'
broken "round 2 names the page and the retrieval time" \
	sub stublog/call-2/prompt.md 's/T[0-9]{2}:[0-9]{2}Z//g'
broken "the manifest of round 2 lists the web passage" \
	sub stublog/call-2/prompt.md '/^manifest: web:/d'
broken "round 2 says that the second page could not be confirmed" \
	sub stublog/call-2/prompt.md '/[Ll]ink[Cc]heck|\[(O|E)2/d'
broken "report names the page and the retrieval time" \
	sub agent-output.md 's/T[0-9]{2}:[0-9]{2}Z//g'
broken "report shows the passage" \
	sub agent-output.md '/RFC 2606, sections 2 and 3:/d'
broken "report says that the second page could not be confirmed" \
	sub agent-output.md '/[Ll]ink[Cc]heck/d'
