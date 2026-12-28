#!/usr/bin/env bash
# Test scripts/codex-call.sh against the stub codex CLI. Free and fast: no
# Claude session, no Codex call.
# Usage: run.sh
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$HERE/../../plugins/codex-debate/skills/codex-debate/scripts/codex-call.sh"
# Not below $HOME: parent folders are searched for rules.
ROOT="$(TMPDIR=/tmp mktemp -d)" || exit 1
trap 'rm -rf "$ROOT"' EXIT
# The suite runs a copy that differs in one line, the folder of the system
# configuration: the /etc/codex of this machine must play no part, and a test
# cannot write there.
SYSTEM="$ROOT/system"
CALL="$ROOT/codex-call.sh"
sed "s|^SYSTEM_CODEX=/etc/codex\$|SYSTEM_CODEX=$SYSTEM|" "$SCRIPT" > "$CALL" || exit 1
SID="0199aaaa-bbbb-7ccc-8ddd-eeeeffff0001"
OTHER="0199aaaa-bbbb-7ccc-8ddd-eeeeffff0002"

pass=0
fail=0
ok() { # ok <name> <condition exit code>
    if [ "$2" -eq 0 ]; then
        echo "ok   - $1"
        pass=$((pass + 1))
    else
        echo "FAIL - $1"
        fail=$((fail + 1))
        printf '%s\n' "$OUT" | sed 's/^/       | /'
    fi
}

setup() { # fresh debate directory, replies and stub log for one case
    CASE="$(mktemp -d "$ROOT/case.XXXXXX")" || exit 1
    D="$CASE/debate"
    mkdir "$D" "$CASE/bin" "$CASE/log" "$CASE/replies" "$CASE/codex-home" "$CASE/cwd"
    # Never look at the real rules of whoever runs the tests.
    export CODEX_HOME="$CASE/codex-home"
    cd "$CASE/cwd" || exit 1
    cp "$HERE/../codex-debate/bin/codex" "$CASE/bin/codex"
    OUT=""
    RC=0
}
reply() { printf '%b' "$2" > "$CASE/replies/reply-$1.md"; }
header() { # header <n> <approval> <sandbox> <session> [extra line]
    {
        echo "--------"
        echo "workdir: /tmp/$OTHER"
        echo "model: gpt-6.3-astra"
        echo "approval: $2"
        echo "sandbox: $3"
        [ -z "${5:-}" ] || echo "$5"
        echo "session id: $4"
        echo "--------"
    } > "$CASE/replies/header-$1"
}
call() { # call <type> <tag> [args]: writes the prompt, runs the script
    local type="$1" tag="$2"
    shift 2
    [ -e "$D/$tag.prompt.md" ] || echo "prompt $tag" > "$D/$tag.prompt.md"
    OUT="$(PATH="$CASE/bin:$PATH" STUB_LOG="$CASE/log" STUB_REPLIES="$CASE/replies" \
        bash "$CALL" "$type" "$D" "$tag" "$@" 2>&1)"
    RC=$?
}
expect() { # expect <name> <result> <exit code>
    [ "$(printf '%s\n' "$OUT" | tail -n 1)" = "RESULT: $2" ] && [ "$RC" -eq "$3" ]
    ok "$1 -> $2" $?
}
has() { # has <n> <argument>: call n received exactly this argument
    grep -qxF -- "$2" "$CASE/log/call-$1/argv.txt"
}
pair() { # pair <n> <flag> <value>
    grep -A1 -xF -- "$2" "$CASE/log/call-$1/argv.txt" | grep -qxF -- "$3"
}
only() { # only <n> <argument>...: call n got the safe command, then exactly these arguments; shows the difference
    # With TEXT_ONLY=yes the safe command is that of a text-only debate.
    local n="$1"
    shift
    {
        cat "$HERE/safe-prefix.txt"
        printf '%s\n' -c 'default_permissions=":read-only"' --color never
        [ "${TEXT_ONLY:-no}" = no ] || printf '%s\n' -c 'project_root_markers=[]'
        printf -- '--disable\n%s\n' apps image_generation memories multi_agent_v2 plugins
        [ "${TEXT_ONLY:-no}" = no ] || printf -- '--disable\n%s\n' shell_tool view_image
        printf -- '--disable\n%s\n' goals unbounded_connection_retries
        printf '%s\n' "$@"
    } | diff -u - "$CASE/log/call-$n/argv.txt"
}
started_in() { # started_in <folder> <n>...: these calls started Codex there
    local folder n
    folder="$(cd "$1" && pwd -P)" || return 1
    shift
    for n in "$@"; do
        [ "$(tail -n 1 "$CASE/log/call-$n/cwd")" = "$folder" ] || return 1
    done
}
says() { # says <line>...: the output holds each of these lines
    local line
    for line in "$@"; do
        printf '%s\n' "$OUT" | grep -qxF -- "$line" || return 1
    done
}
withheld() { # withheld <tag>: the reply is there, but not under the name of a checked one
    [ -s "$D/$1.unchecked.md" ] && [ ! -e "$D/$1.reply.md" ] && ! printf '%s\n' "$OUT" | grep -q '^reply:'
}
calls() { find "$CASE/log" -name 'call-*' | wc -l | tr -d ' '; }
GOOD='1. Point.\n\nVERDICT: DISPUTE REMAINS\n'
OUT=""
[ "$(grep -cx 'SYSTEM_CODEX=/etc/codex' "$SCRIPT")" = 1 ] &&
    grep -qxF "SYSTEM_CODEX=$SYSTEM" "$CALL" &&
    sed "s|^SYSTEM_CODEX=$SYSTEM\$|SYSTEM_CODEX=/etc/codex|" "$CALL" | cmp -s - "$SCRIPT"
ok "the script under test differs from the shipped one only in the system folder" $?
AGREE='Fine.\n\nVERDICT: AGREEMENT\n'
BAD='1. Point.\n\nI agree.\n'

# --- normal debate, and the exact safe command on every call ---
setup
reply 1 "$GOOD"
reply 2 "$AGREE"
printf 'First charge\n\n  subject one\nend one\n' > "$D/r1.prompt.md"
printf '[O1: conceded]\n\n  subject two\nend two\n' > "$D/r2.prompt.md"
# Names that a custom model list can hold.
call round r1 --new --model @x/gpt-x@v2 --effort x-high --web-search live
expect "first round" ok 0
printf '%s\n' "$OUT" | grep -qx 'model: @x/gpt-x@v2' && printf '%s\n' "$OUT" | grep -qx 'effort: x-high'
ok "model and effort are reported" $?
printf '%s\n' "$OUT" | grep -qx 'verdict: DISPUTE REMAINS'
ok "verdict is reported" $?
printf '%s\n' "$OUT" | grep -qx "session: $(sed -n 's/^session=//p' "$D/state")"
ok "the session id is reported, for the delete command of the report" $?
says 'call: round r1' 'approval: never' 'sandbox: read-only' "log: $D/r1.log" "reply: $D/r1.reply.md"
ok "the call, the safe settings, the log and the reply are reported" $?
cmp -s "$CASE/replies/reply-1.md" "$D/r1.reply.md" && [ ! -e "$D/r1.unchecked.md" ]
ok "a checked reply is there whole, under its final name only" $?
call round r2
expect "second round" ok 0
says 'call: round r2' 'verdict: AGREEMENT'
ok "an agreement is reported" $?
for n in 1 2; do
    cmp -s "$D/r$n.prompt.md" "$CASE/log/call-$n/prompt.md"
    ok "call $n passes the whole prompt on stdin" $?
done
only 1 --no-read-memories -m @x/gpt-x@v2 --effort x-high --web-search live -o "$D/r1.unchecked.md" - &&
    only 2 resume -m @x/gpt-x@v2 --effort x-high --web-search live -o "$D/r2.unchecked.md" "$SID" -
ok "both calls get exactly the expected arguments" $?
printf '%s\n' "$OUT" | grep -qx 'features off: apps image_generation memories multi_agent_v2 plugins' &&
    ! printf '%s\n' "$OUT" | grep -q '^features not found:'
ok "the features turned off are reported" $?

# --- without options, model, effort and web search stay with the user's Codex configuration ---
setup
reply 1 "$GOOD"
reply 2 "$AGREE"
call round r1 --new
call round r2
only 1 --no-read-memories -o "$D/r1.unchecked.md" - && only 2 resume -o "$D/r2.unchecked.md" "$SID" -
ok "calls without options pass no model, effort, web search mode or anything else" $?

# --- color forced by the environment must not break the header check ---
setup
reply 1 "$GOOD"
reply 2 "$AGREE"
FORCE_COLOR=1
export FORCE_COLOR
call round r1 --new
expect "forced color, first call" ok 0
call round r2
expect "forced color, resumed call" ok 0
unset FORCE_COLOR
pair 1 --color never && pair 2 --color never && [ ! -f "$CASE/log/call-2/rejected.txt" ]
ok "color is off on every call, before resume" $?

# An empty FORCE_COLOR forces color too.
setup
reply 1 "$GOOD"
FORCE_COLOR=""
export FORCE_COLOR
call round r1 --new
expect "forced color with an empty value" ok 0
unset FORCE_COLOR

# --- the feature list is read before each call, not remembered ---
setup
reply 1 "$GOOD"
reply 2 "$AGREE"
call round r1 --new
STUB_FEATURES="apps"
export STUB_FEATURES
call round r2
expect "feature list changes between calls" ok 0
unset STUB_FEATURES
pair 1 --disable multi_agent_v2 && ! pair 2 --disable multi_agent_v2 && pair 2 --disable apps
ok "the second call follows the new feature list" $?
printf '%s\n' "$OUT" | grep -qx 'features not found: image_generation memories multi_agent_v2 plugins'
ok "the second call reports the features that are gone" $?

# --- features: only names this Codex knows are disabled ---
setup
reply 1 "$GOOD"
reply 2 "$AGREE"
STUB_FEATURES="apps shell_tool"
export STUB_FEATURES
call round r1 --new
expect "a feature this Codex does not know" ok 0
pair 1 --disable apps && ! has 1 multi_agent_v2 && ! has 1 unbounded_connection_retries && ! has 1 goals
ok "only the known feature is disabled" $?
printf '%s\n' "$OUT" | grep -qx 'features off: apps' &&
    printf '%s\n' "$OUT" | grep -qx 'features not found: image_generation memories multi_agent_v2 plugins'
ok "the missing features are reported" $?
call round r2
expect "resume with one known feature" ok 0
STUB_FEATURES="shell_tool"
setup
reply 1 "$GOOD"
call round r1 --new
expect "no feature to turn off" ok 0
! has 1 --disable && printf '%s\n' "$OUT" | grep -qx 'features off: none'
ok "nothing is disabled and the output says so" $?
STUB_FEATURES="apps_mcp_path_override image_generation_animation remote_plugins my_goals shell_tool"
setup
reply 1 "$GOOD"
call round r1 --new
expect "features whose names only start or end like the ones to turn off" ok 0
! has 1 --disable && printf '%s\n' "$OUT" | grep -qx 'features not found: apps image_generation memories multi_agent_v2 plugins'
ok "a longer feature name does not count as the feature" $?
unset STUB_FEATURES

# --- a search mode of the user reaches Codex as it is, on every call ---
for mode in disabled cached indexed; do
    setup
    reply 1 "$GOOD"
    reply 2 "$AGREE"
    call round r1 --new --web-search "$mode"
    call round r2
    only 1 --no-read-memories --web-search "$mode" -o "$D/r1.unchecked.md" - &&
        only 2 resume --web-search "$mode" -o "$D/r2.unchecked.md" "$SID" -
    ok "the search mode $mode is passed on both calls" $?
done

# --- a model or an effort alone reaches Codex as well, on every call ---
while read -r option flag value; do
    setup
    reply 1 "$GOOD"
    reply 2 "$AGREE"
    call round r1 --new "$option" "$value"
    call round r2
    only 1 --no-read-memories "$flag" "$value" -o "$D/r1.unchecked.md" - &&
        only 2 resume "$flag" "$value" -o "$D/r2.unchecked.md" "$SID" -
    ok "$option alone is passed on both calls" $?
done << 'EOF'
--model -m gpt-5.5
--effort --effort high
EOF

# --- text only: no tool that runs a command or opens an image, on every call ---
setup
reply 1 "$BAD"
reply 2 "$AGREE"
reply 3 "$AGREE"
call round r1 --new --text-only
expect "text only, malformed verdict" retry-verdict 10
call retry r1-retry
call round r2
expect "text only, last round" ok 0
TEXT_ONLY=yes only 1 --no-read-memories --no-subagents --web-search disabled -o "$D/r1.unchecked.md" - &&
    TEXT_ONLY=yes only 2 resume --web-search disabled -o "$D/r1-retry.unchecked.md" "$SID" - &&
    TEXT_ONLY=yes only 3 resume --web-search disabled -o "$D/r2.unchecked.md" "$SID" -
ok "--text-only turns off the command tool, the image viewer and web search on every call, and nothing else" $?
started_in "$D/empty" 1 2 3 && grep '^folder ' "$CASE/log/features.txt" | sort -u | grep -c . | grep -qx 1 &&
    grep -qxF "folder $(cd "$D/empty" && pwd -P)" "$CASE/log/features.txt"
ok "--text-only: Codex starts and lists its features in an empty folder, on every call" $?
says 'features off: apps image_generation memories multi_agent_v2 plugins shell_tool view_image'
ok "--text-only: the output names both" $?
touch "$D/empty/AGENTS.md"
call round r3
expect "the empty folder holds a file" not-called 2
mv "$D/empty/AGENTS.md" "$CASE/" && mkdir "$D/empty/.codex"
call round r3
expect "the empty folder holds a hidden folder" not-called 2
mv "$D/empty" "$CASE/moved"
call round r3
expect "the empty folder is gone" not-called 2
calls | grep -qx 3
ok "without an empty folder Codex does not run" $?
setup
reply 1 "$GOOD"
reply 2 "$AGREE"
call round r1 --new --web-search cached --text-only
call round r2
pair 1 --web-search cached && pair 2 --web-search cached
ok "--text-only: a search mode that the user named wins, on every call" $?
# Without one of the two switches, --text-only would leave Codex a tool.
for gone in shell_tool view_image; do
    all="apps image_generation memories multi_agent_v2 plugins shell_tool view_image"
    setup
    reply 1 "$GOOD"
    export STUB_FEATURES="${all/ $gone/}"
    call round r1 --new --text-only
    expect "--text-only without the feature $gone" not-called 2
    printf '%s\n' "$OUT" | grep '^reason: ' | grep -qF " $gone," && [ "$(calls)" = 0 ]
    ok "--text-only without the feature $gone: the reason names it, and Codex did not run" $?
    unset STUB_FEATURES
    call round r1 --new --text-only
    expect "--text-only, first call after $gone is back" ok 0
    export STUB_FEATURES="${all/ $gone/}"
    call round r2
    expect "--text-only, later call without the feature $gone" not-called 2
    calls | grep -qx 1
    ok "--text-only, later call without the feature $gone: Codex did not run" $?
    unset STUB_FEATURES
done
# The rules and profiles of the user's project still lead to the question.
setup
reply 1 "$GOOD"
mkdir -p "$CASE/cwd/.codex/rules"
echo 'prefix_rule(pattern = ["git", "push"], decision = "forbidden")' > "$CASE/cwd/.codex/rules/team.rules"
echo 'default_permissions = "locked"' > "$CASE/cwd/.codex/config.toml"
call round r1 --new --text-only
expect "a rule of the user's project, --text-only" confirm-rules 3
printf '%s\n' "$OUT" | grep -q '^rule: .*/cwd/' && printf '%s\n' "$OUT" | grep -q '^permissions: .*/cwd/'
ok "--text-only: the question names the rule and the profile" $?
call round r1 --new --text-only --rules-confirmed
expect "a rule of the user's project, --text-only, confirmed" ok 0
started_in "$D/empty" 1
ok "--text-only: Codex then starts in the empty folder" $?

# --- verdict retries ---
setup
reply 1 "$BAD"
reply 2 "$BAD"
call round r1 --new
expect "malformed first verdict" retry-verdict 10
cmp -s "$CASE/replies/reply-1.md" "$D/r1.reply.md" && says "reply: $D/r1.reply.md"
ok "a reply with a malformed verdict can be read" $?
call round r2
expect "a new round cannot skip the retry" not-called 2
call retry r1-retry
expect "second malformed verdict" failed 30
withheld r1-retry
ok "second malformed verdict: the reply is withheld" $?
call retry r1-retry2
expect "a second retry is refused" not-called 2
has 2 "$SID"
ok "first-call session survives a malformed verdict" $?
setup
reply 1 "$BAD"
echo 1 > "$CASE/replies/rc-2"
reply 3 "$AGREE"
call round r1 --new
call retry r1-retry
expect "a retry that Codex fails" failed 30
call retry r1-retry2
expect "no second retry after it" not-called 2
[ "$(calls)" = 2 ]
ok "the second retry did not reach Codex" $?
for body in 'VERDICT: AGREEMENT\nVERDICT: AGREEMENT\n' 'VERDICT: AGREEMENT\nmore\n' 'VERDICT: agreement\n' 'VERDICT: AGREEMENT.\n' \
    'VERDICT: DISPUTE REMAINS\nVERDICT: AGREEMENT\n' 'VERDICT:DISPUTE REMAINS\nVERDICT: AGREEMENT\n'; do
    setup
    reply 1 "$body"
    call round r1 --new
    expect "verdict grammar: $body" retry-verdict 10
done
setup
reply 1 '1. Point.\r\n\r\nVERDICT: DISPUTE REMAINS\r\n'
call round r1 --new
expect "a verdict with a CRLF line end" ok 0
printf '%s\n' "$OUT" | grep -qx 'verdict: DISPUTE REMAINS'
ok "a verdict with a CRLF line end is printed without it" $?
setup
reply 1 'My VERDICT: line follows.\n\nVERDICT: AGREEMENT\n  \n'
call round r1 --new
expect "a reply that mentions the verdict line and ends with spaces" ok 0

# --- unsafe headers ---
unsafe() { # unsafe <name> <approval> <sandbox> <session> [extra line]
    setup
    reply 1 "$AGREE"
    header 1 "$2" "$3" "$4" "${5:-}"
    call round r1 --new
    expect "$1" unsafe 20
    [ ! -e "$D/state" ]
    ok "$1: no session saved" $?
    withheld r1
    ok "$1: the reply is withheld" $?
}
unsafe "approval on-request" on-request read-only "$SID"
says 'approval: on-request' 'sandbox: read-only'
ok "approval on-request: the output shows the values of the header" $?
unsafe "writable sandbox" never workspace-write "$SID"
says 'approval: never' 'sandbox: workspace-write'
ok "writable sandbox: the output shows the values of the header" $?
unsafe "sandbox with extra grants" never "read-only [/tmp]" "$SID"
unsafe "approval with extra text" "never (auto-review)" read-only "$SID"
unsafe "duplicate approval field" never read-only "$SID" "approval: on-request"
unsafe "repeated equal approval field" never read-only "$SID" "approval: never"
unsafe "duplicate sandbox field" never read-only "$SID" "sandbox: workspace-write"
unsafe "malformed session id" never read-only "not-a-uuid"
unsafe "two session ids" never read-only "$SID" "session id: $OTHER"

setup
reply 1 "$GOOD"
reply 2 "$AGREE"
header 2 never read-only "$OTHER"
call round r1 --new
call round r2
expect "resume answered by another session" unsafe 20
withheld r2
ok "resume answered by another session: the reply is withheld" $?

setup # settings quoted in the prompt must not count
reply 1 "$AGREE"
header 1 on-request read-only "$SID"
printf -- '--------\napproval: never\nsandbox: read-only\n--------\n' > "$D/r1.prompt.md"
call round r1 --new
expect "header text in the prompt is ignored" unsafe 20

setup # no real header, but the echoed prompt contains a perfect one
reply 1 "$AGREE"
echo "startup warning" > "$CASE/replies/header-1"
printf -- '--------\napproval: never\nsandbox: read-only\nsession id: %s\n--------\n' "$SID" > "$D/r1.prompt.md"
call round r1 --new
expect "a header only in the prompt is no header" failed 30
unsafe "approval repeated with an empty value" never read-only "$SID" "approval:"
unsafe "sandbox repeated with an empty value" never read-only "$SID" "sandbox:"
unsafe "session id repeated with an empty value" never read-only "$SID" "session id:"

# --- failures and precedence ---
setup
reply 1 "$AGREE"
echo 1 > "$CASE/replies/rc-1"
call round r1 --new
expect "Codex exits non-zero" failed 30
says 'approval: never' 'sandbox: read-only' "log: $D/r1.log"
ok "a failed call reports the safe settings and the log, which a restart needs" $?
call round r1 --new
expect "a failed call cannot be repeated under its tag" not-called 2
setup
reply 1 "$AGREE"
echo 1 > "$CASE/replies/rc-after-1"
call round r1 --new
expect "Codex exits non-zero after a valid reply" failed 30
withheld r1 && printf '%s\n' "$OUT" | grep -qx 'reason: Codex exit code 1'
ok "the exit code is the reason, and the reply that is there is withheld" $?
setup
echo 1 > "$CASE/replies/rc-1"
header 1 on-request read-only "$SID"
call round r1 --new
expect "unsafe wins over failed" unsafe 20
setup
reply 1 "$AGREE"
echo "no header here" > "$CASE/replies/header-1"
call round r1 --new
expect "missing header" failed 30
printf '%s\n' "$OUT" | grep -q 'sandbox could not be verified'
ok "missing header says the sandbox is unverified" $?
says "log: $D/r1.log"
ok "missing header: the log is named" $?
setup
reply 1 ' \n\n'
call round r1 --new
expect "blank reply" failed 30
setup
echo 0 > "$CASE/replies/rc-1"
call round r1 --new
expect "no reply file after exit code 0" failed 30
printf '%s\n' "$OUT" | grep -qx 'reason: no reply file' && [ ! -e "$D/state" ]
ok "the missing reply file is the reason, and no state is saved" $?

# --- misuse: Codex must not run ---
misuse() { # misuse <name> <type> <tag> [args], in a prepared case
    local name="$1" before
    shift
    before="$(calls)"
    call "$@"
    expect "$name" not-called 2
    [ "$(calls)" = "$before" ]
    ok "$name: Codex did not run" $?
}
setup
reply 1 "$GOOD"
misuse "unknown flag" round r1 --new --add-dir /
misuse "sandbox flag" round r1 --new -s workspace-write
misuse "unknown type" write r1 --new
misuse "bad tag" round ../r1 --new
misuse "tag with newline" round 'r1
x' --new
misuse "retry as first call" retry r1 --new
misuse "round without a session" round r1
misuse "--text-only for a later call" round r1 --text-only
misuse "option without value" round r1 --new --model
misuse "option value that looks like a flag" round r1 --new --model --yolo
misuse "option given twice" round r1 --new --model a --model b
misuse "effort with a space" round r1 --new --effort 'x high'
misuse "bad web search mode" round r1 --new --web-search sometimes
setup
reply 1 "$GOOD"
STUB_FEATURES_RC=1
export STUB_FEATURES_RC
misuse "feature list cannot be read" round r1 --new
unset STUB_FEATURES_RC
STUB_FEATURES=""
export STUB_FEATURES
misuse "empty feature list" round r1 --new
unset STUB_FEATURES
: > "$D/empty.prompt.md"
misuse "empty prompt" round empty --new
ln -s /nonexistent/target "$D/dangling.reply.md"
misuse "dangling symlink as output" round dangling --new
echo old > "$D/unchecked.unchecked.md"
misuse "tag of a call whose reply was withheld" round unchecked --new
call round r1 --new
misuse "tag used twice" round r1
misuse "second --new in one directory" round r2 --new
misuse "options on a later call" round r2 --web-search live
misuse "a model on a later call" round r2 --model gpt-5.5
misuse "retry without a malformed verdict" retry r2
cp "$D/state" "$CASE/state.good"
for edit in '/^session=/d' '/^text_only=/d' '/^model=/d' 's/^text_only=.*/text_only=maybe/' 's/^session=.*/session=x/' 's/^model=.*/model=--yolo/' '1d;2d;3d'; do
    sed "$edit" "$CASE/state.good" > "$D/state"
    misuse "damaged state ($edit)" round r2
done
{
    cat "$CASE/state.good"
    echo "text_only=yes"
} > "$D/state"
misuse "duplicate state field" round r2
rm "$D/state"
misuse "lost state" round r2

# --- restrictive command rules need the user's answer ---
rules_case() { # rules_case <file> <content>: one rules file, then a first call
    setup
    reply 1 "$GOOD"
    mkdir -p "$(dirname "$CASE/$1")"
    printf '%b' "$2" > "$CASE/$1"
}
asks() { # asks <name>: the first call stops, and works once confirmed
    call round r1 --new
    expect "$1" confirm-rules 3
    [ "$(calls)" = 0 ] && [ ! -e "$D/state" ]
    ok "$1: Codex did not run" $?
    call round r1 --new --rules-confirmed
    expect "$1, confirmed" ok 0
}
no_question() { # no_question <name>
    call round r1 --new
    expect "$1" ok 0
}
FORBID='prefix_rule(pattern=["cat", ".env"], decision="forbidden")\n'
rules_case codex-home/rules/default.rules "$FORBID"
call round r1 --new
printf '%s\n' "$OUT" | grep -qxF "rule: $CASE/codex-home/rules/default.rules:1:$(printf '%b' "$FORBID")"
ok "the rule is shown with file and line" $?
asks "forbidden in the user rules"
rules_case codex-home/rules/default.rules "prefix_rule(['x'], 'prompt')\n"
asks "prompt, positional and in single quotes"
rules_case codex-home/rules/other.rules 'prefix_rule(\n  pattern = ["x"],\n  decision = "prompt",\n)\n'
asks "rule over several lines in another file"
rules_case cwd/.codex/rules/team.rules "$FORBID"
asks "project rule in the current directory"
rules_case .codex/rules/team.rules "$FORBID"
asks "project rule in a parent directory"
rules_case real/.codex/rules/team.rules "$FORBID"
mkdir "$CASE/real/sub"
ln -s "$CASE/real/sub" "$CASE/link"
cd "$CASE/link" || exit 1
asks "project entered through a symlink"
rules_case codex-home/rules/a.rules "$FORBID$FORBID"
printf '%b' "prefix_rule(['x'], 'prompt')\n" > "$CODEX_HOME/rules/b.rules"
call round r1 --new
printf '%s\n' "$OUT" | grep -c '^rule: ' | grep -qx 3
ok "every rule in every file is listed" $?
rules_case home/.codex/rules/default.rules "$FORBID"
unset CODEX_HOME
HOME="$CASE/home" call round r1 --new
expect "default Codex home" confirm-rules 3
# The debate directory must belong to the caller. Without the check, this call
# would fail later and for another reason, so the reason is compared.
if [ "$(id -u)" -ne 0 ]; then # root owns every folder
    setup
    OUT="$(PATH="$CASE/bin:$PATH" STUB_LOG="$CASE/log" STUB_REPLIES="$CASE/replies" bash "$CALL" round / r1 --new 2>&1)"
    RC=$?
    expect "a debate directory of another user" not-called 2
    printf '%s\n' "$OUT" | grep -qx 'reason: not your directory: /'
    ok "a debate directory of another user: the reason says so" $?
fi
# From the debate directory the rules of the project would not be found.
setup
reply 1 "$GOOD"
cd "$D" || exit 1
misuse "first call from the debate directory" round r1 --new
if [ "$(id -u)" -ne 0 ]; then # root can read everything
    rules_case codex-home/rules/default.rules "$FORBID"
    chmod 000 "$CODEX_HOME/rules/default.rules"
    asks "unreadable rules file"
    rm -f "$D/state" "$D"/r1.reply.md "$D/r1.log"
    call round r1 --new
    says "rule: $CODEX_HOME/rules/default.rules: cannot be read"
    ok "unreadable rules file: the question names it" $?
fi
rules_case codex-home/rules/default.rules 'prefix_rule(pattern=["touch"], decision="allow")\nprefix_rule(pattern=["ls"])\n'
no_question "allow rules"
rules_case codex-home/rules/default.rules "  # $FORBID"
no_question "a commented rule"
rules_case codex-home/rules/default.rules "# $FORBID$FORBID$FORBID"
call round r1 --new
rule="$(printf '%b' "$FORBID")"
file="$CODEX_HOME/rules/default.rules"
printf '%s\n' "$OUT" | grep '^rule: ' > "$CASE/shown"
printf 'rule: %s:%s:%s\n' "$file" 2 "$rule" "$file" 3 "$rule" | cmp -s - "$CASE/shown"
ok "each rule behind a commented one is shown, and only those" $?
rules_case codex-home/rules/default.txt "$FORBID"
no_question "a file that is not a rules file"

# --- permission profiles: -s read-only replaces them, so the user decides ---
PROFILE='default_permissions = "locked"\n'
rules_case codex-home/config.toml "model = \"x\"\n  $PROFILE"
call round r1 --new
printf '%s\n' "$OUT" | grep -qxF "permissions: $CASE/codex-home/config.toml:2"
ok "the profile line is shown with file and line" $?
printf '%s\n' "$OUT" | grep -q "^reason: the user must decide: 'rule:' and 'permissions:' lines will not apply"
ok "the reason says what the lines mean" $?
asks "permission profile in the user configuration"
rules_case cwd/.codex/config.toml "$PROFILE"
asks "permission profile in the project configuration"
rules_case .codex/config.toml "[profiles.work]\n$PROFILE"
asks "permission profile of a config profile, in a parent directory"
rules_case codex-home/config.toml '"default_permissions" = "locked"\n'
asks "permission profile with the key in double quotes"
rules_case codex-home/config.toml "'default_permissions'=\"locked\"\n"
asks "permission profile with the key in single quotes"
rules_case codex-home/config.toml 'x = "SECRET" # default_permissions\n'
call round r1 --new
says "permissions: $CODEX_HOME/config.toml:1" && ! printf '%s\n' "$OUT" | grep -q SECRET
ok "of a line in a configuration file only the number is shown" $?
rules_case codex-home/config.toml 'profiles.work.default_permissions = "locked"\n'
asks "permission profile as a dotted key"
rules_case codex-home/config.toml 'profiles = { work = { default_permissions = "locked" } }\n'
asks "permission profile in an inline table"
rules_case codex-home/rules/default.rules "$FORBID"
printf '%b' "$PROFILE" > "$CODEX_HOME/config.toml"
call round r1 --new
printf '%s\n' "$OUT" | grep -c '^rule: ' | grep -qx 1 && printf '%s\n' "$OUT" | grep -c '^permissions: ' | grep -qx 1
ok "a rule and a profile are listed together" $?
if [ "$(id -u)" -ne 0 ]; then # root can read everything
    rules_case codex-home/config.toml "$PROFILE"
    chmod 000 "$CODEX_HOME/config.toml"
    asks "unreadable configuration file"
fi
rules_case codex-home/config.toml '# default_permissions = "locked"\nmodel = "x"\nsandbox_mode = "read-only"\n'
no_question "a commented profile line and other settings"
rules_case codex-home/config.toml "# $PROFILE$PROFILE"
call round r1 --new
expect "a profile line behind a commented one" confirm-rules 3

# --- the system configuration: its files stay active, so each one is a question ---
system_case() { # system_case <file> <content>
    rm -rf "$SYSTEM"
    rules_case "system/$1" "$2"
    mv "$CASE/system" "$SYSTEM"
}
system_case config.toml "$PROFILE"
call round r1 --new
says "permissions: $SYSTEM/config.toml:1"
ok "a permission profile in the system configuration is named" $?
asks "permission profile in the system configuration"
system_case config.toml 'model = "x"\n'
no_question "a system configuration without a permission profile"
for file in managed_config.toml requirements.toml rules/team.rules; do
    system_case "$file" 'x = "SECRET"\n'
    call round r1 --new
    says "system: $SYSTEM/$file" && ! printf '%s\n' "$OUT" | grep -q SECRET
    ok "the system's $file is named, without its content" $?
    printf '%s\n' "$OUT" | grep -q "^reason: .*'system:' files stay active and can win over the flags of this call"
    ok "the system's $file: the reason says what that means" $?
    asks "the system's $file"
done
rm -rf "$SYSTEM"
# What every call passes on.
setup
reply 1 "$GOOD"
reply 2 "$AGREE"
call round r1 --new
mkdir -p "$CODEX_HOME/rules"
printf '%b' "$FORBID" > "$CODEX_HOME/rules/default.rules"
call round r2
expect "later calls do not ask again" ok 0
misuse "confirmation on a later call" round r3 --rules-confirmed

# --- interruption: Codex is stopped, the header is still judged ---
interrupt() { # interrupt <name> <result> <exit code> [signal], in a prepared case
    local pid tries=0 stub
    reply 1 "$AGREE"
    echo hi > "$D/r1.prompt.md"
    # Without job control Bash starts a background command with SIGINT ignored,
    # and the script could not catch that signal.
    set -m
    PATH="$CASE/bin:$PATH" STUB_LOG="$CASE/log" STUB_REPLIES="$CASE/replies" STUB_SLEEP=20 \
        bash "$CALL" round "$D" r1 --new > "$CASE/out" 2>&1 &
    pid=$!
    set +m
    until [ -f "$CASE/log/call-1/pid" ] || [ "$tries" -ge 50 ]; do
        sleep 0.1
        tries=$((tries + 1))
    done
    kill -"${4:-TERM}" "$pid"
    wait "$pid"
    RC=$?
    OUT="$(cat "$CASE/out")"
    expect "$1" "$2" "$3"
    stub="$(cat "$CASE/log/call-1/pid")"
    if [ -n "${STUB_IGNORE_TERM:-}" ]; then
        printf '%s\n' "$OUT" | grep -q "still running (process $stub)"
        ok "$1: the user learns which process is left" $?
        kill -KILL "$stub"
    else
        [ -n "$stub" ] && ! kill -0 "$stub" 2> /dev/null
        ok "$1: Codex is no longer running" $?
    fi
    [ "$2" != failed ] || printf '%s\n' "$OUT" | grep -q '^reason: the call was interrupted'
    ok "$1: the reason is not one that allows a restart" $?
}
setup
interrupt "interrupted call" failed 30
for signal in INT HUP; do
    # Bash cannot trap a signal that was ignored when it started: SIGINT if this
    # suite runs behind an `&` in a script, SIGHUP under nohup.
    # shellcheck disable=SC2016 # expanded by the inner Bash
    bash -c 'trap "exit 7" "$1"; kill -"$1" $$; exit 1' bash "$signal"
    if [ $? -ne 7 ]; then
        echo "skip - call interrupted with SIG$signal: this run ignores the signal"
        continue
    fi
    setup
    interrupt "call interrupted with SIG$signal" failed 30 "$signal"
done
setup
header 1 on-request read-only "$SID"
interrupt "interrupted call with an unsafe header" unsafe 20
setup
STUB_IGNORE_TERM=1
export STUB_IGNORE_TERM
interrupt "Codex ignores the interruption" unsafe 20
unset STUB_IGNORE_TERM

# --- bad usage, and a state that cannot be saved ---
setup
OUT="$(PATH="$CASE/bin:$PATH" bash "$CALL" round "$D" 2>&1)"
RC=$?
expect "too few arguments" not-called 2
no_mv() { printf '#!/bin/sh\nexit 1\n' > "$CASE/bin/mv" && chmod +x "$CASE/bin/mv"; }
setup
reply 1 "$GOOD"
no_mv
call round r1 --new
expect "state not saved after a call" failed 30
withheld r1 && says 'reason: cannot save the session state'
ok "state not saved after a call: the reason says so, and the reply is withheld" $?
setup
reply 1 "$BAD"
reply 2 "$AGREE"
call round r1 --new
no_mv
call retry r1-retry
expect "state not saved before a retry" not-called 2
[ "$(calls)" = 1 ]
ok "a retry that cannot be recorded is not sent" $?

# --- what the script and Codex write is for the user alone (last: it changes the umask) ---
setup
reply 1 "$GOOD"
umask 022
call round r1 --new
expect "a caller with umask 022" ok 0
[ -s "$D/r1.reply.md" ] && [ -s "$D/r1.log" ] && [ -s "$D/state" ] &&
    ! find "$D" -type f ! -name r1.prompt.md \( -perm -040 -o -perm -004 \) | grep -q .
ok "a caller with umask 022: only the user can read reply, log and state" $?

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
