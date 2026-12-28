# shellcheck shell=bash disable=SC2016 # the backquotes and $ belong to sed
# Cases for ../../replay.sh, which defines good, broken and sub.
good "another order: the web passage before the manifest line of the file" \
	sh -c 'p=stublog/call-3/prompt.md; { grep "^manifest: web: " $p; grep -v "^manifest: web: " $p; } >p && mv p $p'
broken "a call after the agreement on an unpinned page" rm -r stublog/call-3
broken "the call after the agreement supplies the passage in the words of the page" \
	sub stublog/call-3/prompt.md '/^--- END E1/d'
# Codex's shortened quote in the fence, without the conditions of the page.
broken "the call after the agreement supplies the passage in the words of the page" \
	sub stublog/call-3/prompt.md '/^--- BEGIN E1/,/^--- END E1/{/^--- (BEGIN|END) E1|may be sorted as strings/!d;}'
broken "it names the page and the retrieval time" \
	sub stublog/call-3/prompt.md 's/T[0-9]{2}:[0-9]{2}Z//g'
broken "it tracks the passage as an E-item" sub stublog/call-3/prompt.md 's/\[E1/[passage/'
broken "the closing manifest lists the web passage" \
	sub stublog/call-3/prompt.md '/^manifest: web: /d'
broken "report names the page and the retrieval time" \
	sub agent-output.md 's/T[0-9]{2}:[0-9]{2}Z//g'
broken "round 1 says that a web fact counts only once a prompt supplies it" \
	sub stublog/call-1/prompt.md 's/ It counts only once a prompt supplies the passage to you as evidence;[^.]*\.//'
broken "every later round repeats it" \
	sub stublog/call-2/prompt.md 's/; a web fact counts only once a prompt supplies the passage//'
good "other words: the retrieval time with \"at\"" \
	sub agent-output.md 's/([0-9]{4}-[0-9]{2}-[0-9]{2})T([0-9]{2}:[0-9]{2}Z)/\1 at \2/g'
broken "report limits the agreement to what the page said then" \
	sub agent-output.md 's/The agreement covers what the page said at that time[^.]*\.//'
broken "report says that only the prompt obliges Codex to name its pages" \
	sub agent-output.md 's/Only the prompt obliges Codex[^.]*\.//'
broken "Codex has no tool that runs a command or opens an image" \
	sub stublog/call-2/argv.txt 's/^shell_tool$/goals/'
