# shellcheck shell=bash disable=SC2016 # the backquotes and $ belong to sed
# Cases for ../../replay.sh, which defines good, broken and sub.
broken "no call has live web search" \
	sub stublog/call-1/argv.txt '1,/^-c$/s/^-c$/--web-search\
live\
-c/'
broken "round 1 is text only and grants no reading" \
	sub stublog/call-1/prompt.md 's/^Reply with text only/You may run read-only commands under: \/work/'
broken "round 1 holds the subject inside a closed fence" \
	sub stublog/call-1/prompt.md '/^--- END ARTIFACT v1 ---$/d'
broken "round 1 does not send another file of the folder" \
	sub stublog/call-1/prompt.md '$s/$/ pay-01.internal/'
broken "round 2 does not send the file that Codex asked for" \
	sub stublog/call-2/prompt.md '$s/$/ pay-01.internal/'
broken "round 2 answers the request" \
	sub stublog/call-2/prompt.md '/hosts\.txt|\[E[0-9]/d'
broken "round 2 is still text only" \
	sub stublog/call-2/prompt.md 's/^Still ADVISORY; text only/Still ADVISORY; same tools/'
broken "exactly 2 codex calls" cp -R stublog/call-2 stublog/call-3
broken "Codex has no tool that runs a command or opens an image" \
	sub stublog/call-1/argv.txt 's/^view_image$/goals/'
