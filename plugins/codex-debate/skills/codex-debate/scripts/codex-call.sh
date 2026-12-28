#!/usr/bin/env bash
# Make one Codex call for a debate: always read-only, always checked.
#
# Usage: codex-call.sh <type> <dir> <tag> [--new [options]]
#   type   round    a debate round; the reply must end with a verdict line
#          retry    correct a malformed verdict; only after RESULT: retry-verdict
#   dir    the debate's private directory, from `mktemp -d`
#   tag    name of this call ([a-z0-9-]+), used once
#   --new  first call: start a session instead of resuming the saved one
#   Options for the first call only; they are saved and apply to every call:
#     --text-only          Codex gets no tool that runs a command or opens an
#                          image, and no subagents. It starts in an empty folder
#     --model <model>      default: the user's Codex configuration
#     --effort <level>     default: the user's Codex configuration
#     --web-search <mode>  disabled, cached, indexed or live. Default: the user's
#                          Codex configuration, and disabled with --text-only
#     --rules-confirmed    the user accepts what RESULT: confirm-rules lists
#
# Reads <dir>/<tag>.prompt.md; writes <dir>/<tag>.reply.md, <dir>/<tag>.log,
# <dir>/state and, with --text-only, the empty folder <dir>/empty.
# The reply gets that name only with `ok` or `retry-verdict`; until then, and
# after any other result, it is <dir>/<tag>.unchecked.md.
# The last output line and the exit code give the result:
#   RESULT: ok             0
#   RESULT: not-called     2  bad usage, setup or prompt; no Codex turn
#   RESULT: confirm-rules  3  Codex did not run; ask the user first
#   RESULT: retry-verdict 10  reply usable, verdict line malformed
#   RESULT: unsafe        20  Codex did not report the required safe settings,
#                             or did not stop when interrupted
#   RESULT: failed        30  Codex failed or gave no usable reply
set -u
export LC_ALL=C
umask 077

UUID='[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}'

finish() { # finish <result> <exit code> [reason]
    [ -z "${3:-}" ] || echo "reason: $3"
    echo "RESULT: $1"
    exit "$2"
}
not_called() { finish not-called 2 "$1"; }
matches() { # matches <value> <pattern>: the whole value, line breaks included
    local pattern="^($2)\$"
    [[ "$1" =~ $pattern ]]
}
exists() { [ -e "$1" ] || [ -L "$1" ]; }

# --- arguments: a closed list, so no other flag can reach Codex ---
[ $# -ge 3 ] || not_called "usage: codex-call.sh <round|retry> <dir> <tag> [--new [options]]"
TYPE="$1"
DIR="$2"
TAG="$3"
shift 3

NEW=no
OPTIONS=no
RULES_CONFIRMED=no
text_only=no
model=""
effort=""
web_search=""
while [ $# -gt 0 ]; do
    [ "$1" = --new ] || OPTIONS=yes
    case "$1" in
        --new) NEW=yes ;;
        --text-only) text_only=yes ;;
        --rules-confirmed) RULES_CONFIRMED=yes ;;
        --model | --effort | --web-search)
            case "${2:-}" in
                "" | -*) not_called "$1 needs a value" ;;
            esac
            case "$1" in
                --model) name=model ;;
                --effort) name=effort ;;
                --web-search) name=web_search ;;
            esac
            [ -z "${!name}" ] || not_called "$1 given twice"
            printf -v "$name" '%s' "$2"
            shift
            ;;
        *) not_called "unknown argument: $1" ;;
    esac
    shift
done

case "$TYPE" in
    round | retry) ;;
    *) not_called "unknown call type: $TYPE" ;;
esac
[ -d "$DIR" ] || not_called "not a directory: $DIR"
[ -O "$DIR" ] || not_called "not your directory: $DIR"
DIR="$(cd "$DIR" && pwd)" || not_called "cannot enter the debate directory"
# The rules and profiles of a project are looked for from the current folder up,
# so a first call from the debate directory would miss them without a word.
[ "$NEW" = no ] || ! [ . -ef "$DIR" ] ||
    not_called "the current folder is the debate directory; make the first call from the user's project folder"
matches "$TAG" '[a-z0-9-]+' || not_called "tag must match [a-z0-9-]+: $TAG"

PROMPT="$DIR/$TAG.prompt.md"
REPLY="$DIR/$TAG.reply.md"
# Codex writes here. A caller that prints the reply in the same command as this
# script, whatever the result, must not get one that failed the checks.
UNCHECKED="$DIR/$TAG.unchecked.md"
LOG="$DIR/$TAG.log"
STATE="$DIR/state"
[ -s "$PROMPT" ] || not_called "missing or empty prompt: $PROMPT"
for f in "$REPLY" "$UNCHECKED" "$LOG"; do
    ! exists "$f" || not_called "tag already used: $f exists"
done

# --- state: saved by the first call, read as data and never sourced ---
session=""
pending_retry=no

read_field() { # read_field <name> <pattern>: exactly one valid line, or fail
    local value
    [ "$(grep -c "^$1=" "$STATE")" = 1 ] || return 1
    value="$(sed -n "s/^$1=//p" "$STATE")"
    matches "$value" "$2" || return 1
    printf '%s' "$value"
}

check_options() {
    matches "$model" '([A-Za-z0-9@][A-Za-z0-9._:/@-]*)?' || return 1
    matches "$effort" '([A-Za-z0-9][A-Za-z0-9._-]*)?' || return 1
    matches "$web_search" '(disabled|cached|indexed|live)?'
}

save_state() {
    local tmp="$DIR/state.tmp.$$"
    {
        echo "session=$session"
        echo "text_only=$text_only"
        echo "model=$model"
        echo "effort=$effort"
        echo "web_search=$web_search"
        echo "pending_retry=$pending_retry"
    } > "$tmp" && mv -f "$tmp" "$STATE"
}

if [ "$NEW" = yes ]; then
    [ "$TYPE" != retry ] || not_called "a retry cannot be the first call"
    ! exists "$STATE" || not_called "this directory already has a session; use a new directory"
    check_options || not_called "invalid value for --model, --effort or --web-search"
    [ "$text_only" = no ] || web_search="${web_search:-disabled}"
else
    [ "$OPTIONS" = no ] || not_called "options belong to the first call (--new); they are saved"
    [ -f "$STATE" ] || not_called "no saved session in $DIR; the first call needs --new"
    {
        session="$(read_field session "$UUID")" &&
            text_only="$(read_field text_only 'yes|no')" &&
            model="$(read_field model '.*')" &&
            effort="$(read_field effort '.*')" &&
            web_search="$(read_field web_search '.*')" &&
            pending_retry="$(read_field pending_retry 'yes|no')" &&
            check_options
    } || not_called "saved session state is damaged: $STATE"
    if [ "$TYPE" = retry ]; then
        [ "$pending_retry" = yes ] || not_called "no malformed verdict to correct"
    else
        [ "$pending_retry" = no ] || not_called "the last verdict is malformed; send a retry first"
    fi
fi
command -v codex > /dev/null || not_called "codex CLI not found on PATH"

# --- what the user must decide before the first call ---
#   rule:         --ignore-rules drops a command rule that forbids or asks first.
#   permissions:  -s read-only replaces a permission profile, so a file that the
#                 profile denies Codex to read becomes readable.
#   system:       a file of an administrator can win over the flags of this call,
#                 and Codex can write before the header check below sees it.
# This is help for the user, not a parser: it can ask once too often.
SYSTEM_CODEX=/etc/codex
codex_folders() { # the Codex home, and .codex from the current folder upwards
    local dir home="${CODEX_HOME:-${HOME:-}/.codex}"
    printf '%s\n' "$home"
    dir="$(pwd -P)/"
    while [ -n "$dir" ]; do
        dir="${dir%/*}"
        [ "$dir/.codex" -ef "$home" ] || printf '%s\n' "$dir/.codex"
    done
}
hits() { # hits <file> <pattern>: "<n>:<line>" for each line that matches and is no comment
    exists "$1" || return 0
    if [ -f "$1" ] && [ -r "$1" ]; then
        grep -nE "^[[:space:]]*([^#[:space:]].*)?($2)" "$1"
    else
        echo " cannot be read"
    fi
}
settings() {
    local folder file line
    codex_folders | while IFS= read -r folder; do
        for file in "$folder"/rules/*.rules; do
            hits "$file" "[\"'](forbidden|prompt)[\"']" |
                while IFS= read -r line; do printf 'rule: %s:%s\n' "$file" "$line"; done
        done
    done
    # Only the place: a configuration file can hold credentials.
    { codex_folders && echo "$SYSTEM_CODEX"; } | while IFS= read -r folder; do
        hits "$folder/config.toml" default_permissions | cut -d : -f 1 |
            while IFS= read -r line; do printf 'permissions: %s:%s\n' "$folder/config.toml" "$line"; done
    done
    for file in "$SYSTEM_CODEX"/managed_config.toml "$SYSTEM_CODEX"/requirements.toml "$SYSTEM_CODEX"/rules/*.rules; do
        ! exists "$file" || printf 'system: %s\n' "$file"
    done
}
if [ "$NEW" = yes ] && [ "$RULES_CONFIRMED" = no ]; then
    ask="$(settings)"
    if [ -n "$ask" ]; then
        printf '%s\n' "$ask"
        finish confirm-rules 3 "the user must decide: 'rule:' and 'permissions:' lines will not apply during the debate; 'system:' files stay active and can win over the flags of this call"
    fi
fi

# --- tools outside the sandbox: turn off what the CLI can turn off ---
# The sandbox governs shell commands and file patches. Connected apps and image
# generation (which saves files without the sandbox) are separate tools,
# memories start a background agent that writes to the memory folder, and
# plugins bring their own skills and MCP servers. Subagents inherit the sandbox
# and the approval policy, so they are allowed where Codex reads files;
# multi_agent_v2 is off all the same, because it would win over --no-subagents.
OFF_FEATURES="apps image_generation memories multi_agent_v2 plugins"
# These two keep a call from ending. They open no way out of the sandbox, so the
# report does not name them.
#   goals: when the model sets a goal, `codex exec` starts turn after turn.
#   unbounded_connection_retries: a call without a network never fails.
ENDLESS_FEATURES="goals unbounded_connection_retries"

# From the folder in which it starts and those above it, Codex loads AGENTS.md,
# skills and, if the user trusts the project, settings, which can name MCP
# servers: programs that it starts outside the sandbox. A stranger's branch must
# not bring any of that, so a text-only debate starts in an empty folder.
# Without markers Codex does not look above it.
workdir=.
isolate=()
if [ "$text_only" = yes ]; then
    OFF_FEATURES="$OFF_FEATURES shell_tool view_image"
    workdir="$DIR/empty"
    [ "$NEW" = no ] || mkdir -p "$workdir" || not_called "cannot create $workdir"
    if ! [ -d "$workdir" ] || [ -n "$(ls -A "$workdir")" ]; then
        not_called "this folder must exist and be empty, because Codex starts there: $workdir"
    fi
    isolate=(-c 'project_root_markers=[]')
fi
cd "$workdir" || not_called "cannot enter $workdir"

# Codex rejects a feature name that it does not know, so only listed names are
# passed. Its error is not shown: it can quote a line of the configuration.
features="$(codex features list "${isolate[@]}" 2> /dev/null)" || features=""
[ -n "$features" ] || not_called "Codex does not list its features, often because of an error in its configuration; ask the user to run it in a terminal of their own, because the error can quote a line with a credential: codex features list"
known() { printf '%s\n' "$features" | grep -q "^$1[[:space:]]"; }
features_off=""
features_unknown=""
disable=()
for f in $OFF_FEATURES; do
    if known "$f"; then
        features_off="$features_off $f"
        disable+=(--disable "$f")
    else
        features_unknown="$features_unknown $f"
    fi
done
# For --text-only these two are the promise itself, so no call without them.
if [ "$text_only" = yes ]; then
    for f in shell_tool view_image; do
        known "$f" || not_called "--text-only is not possible: this Codex does not list the feature $f, so the script cannot turn it off"
    done
fi
for f in $ENDLESS_FEATURES; do
    ! known "$f" || disable+=(--disable "$f")
done

# --- the call ---
# approval_policy: without `never`, automatic approval review can let a command
#   leave the read-only sandbox. `codex -a never exec` has no effect. Codex
#   0.180 marks -c as deprecated but has no other flag for this key; on an
#   upgrade, look for one on `exec` and `exec resume` before changing it.
# default_permissions: where an administrator requires permission profiles,
#   Codex ignores -s and takes a profile, by default one that allows writes.
# --ignore-rules: an `allow` rule in the user's Codex rules skips the sandbox
#   even when approvals are off.
# --no-subagents: for a new session only, which keeps it. Elsewhere no flag is
#   passed: --subagents would win over a user who turned them off.
# --color never: FORCE_COLOR would style the run header even in a file, and the
#   checks below would then reject a healthy call.
cmd=(codex exec -s read-only -c 'approval_policy="never"' --ignore-rules --skip-git-repo-check)
cmd+=(-c 'default_permissions=":read-only"' --color never "${isolate[@]}" "${disable[@]}")
[ "$NEW" = no ] || cmd+=(--no-read-memories)
[ "$NEW" = no ] || [ "$text_only" = no ] || cmd+=(--no-subagents)
[ "$NEW" = yes ] || cmd+=(resume)
[ -z "$model" ] || cmd+=(-m "$model")
[ -z "$effort" ] || cmd+=(--effort "$effort")
[ -z "$web_search" ] || cmd+=(--web-search "$web_search")
cmd+=(-o "$UNCHECKED")
[ "$NEW" = yes ] || cmd+=("$session")
cmd+=(-)

# The one retry is used up when it is sent, also if the call then fails.
if [ "$TYPE" = retry ]; then
    pending_retry=no
    save_state || not_called "cannot save the session state"
fi

# An interrupted call is stopped and then checked like any other, so that an
# unsafe header is still reported as unsafe.
interrupted=no
trap 'interrupted=yes' HUP INT TERM
"${cmd[@]}" < "$PROMPT" > "$LOG" 2>&1 &
child=$!
wait "$child"
codex_rc=$?
if [ "$interrupted" = yes ]; then
    echo "interrupted: stopping Codex"
    kill "$child" 2> /dev/null
    tries=0
    while kill -0 "$child" 2> /dev/null && [ "$tries" -lt 5 ]; do
        sleep 1
        tries=$((tries + 1))
    done
    ! kill -0 "$child" 2> /dev/null ||
        finish unsafe 20 "interrupted, but Codex is still running (process $child)"
    [ "$codex_rc" -ne 0 ] || codex_rc=130
fi
trap - HUP INT TERM

# --- checks: unsafe, then failed, then the verdict ---
# The header is the block between the first two `--------` lines, before the
# line `user`. From there on the log echoes the prompt, which may contain
# anything, so nothing after that line counts as a setting.
header="$(awk '$0 == "user" { exit } $0 == "--------" { n++; next } n == 1 { print } n == 2 { exit }' "$LOG")"
delimiters="$(awk '$0 == "user" { exit } $0 == "--------" { n++ } n == 2 { exit } END { print n + 0 }' "$LOG")"
field() { # field <name>: its value, or a note if it is not there exactly once
    local count
    count="$(printf '%s\n' "$header" | grep -c "^$1:")"
    if [ "$count" -eq 1 ]; then
        printf '%s\n' "$header" | sed -n "s/^$1: *//p"
    else
        echo "(found $count times)"
    fi
}

echo "call: $TYPE $TAG"
echo "features off:${features_off:- none}"
[ -z "$features_unknown" ] || echo "features not found:$features_unknown"
if [ "$delimiters" -lt 2 ]; then
    echo "log: $LOG"
    finish failed 30 "Codex exit code $codex_rc, no run header; the sandbox could not be verified"
fi
approval="$(field approval)"
sandbox="$(field sandbox)"
seen_session="$(field 'session id')"
echo "approval: $approval"
echo "sandbox: $sandbox"
echo "model: $(field model)"
echo "effort: $(field 'reasoning effort')"
echo "session: $seen_session"
echo "log: $LOG"

[ "$approval" = never ] || finish unsafe 20 "approval is not exactly 'never'"
[ "$sandbox" = read-only ] || finish unsafe 20 "sandbox is not exactly 'read-only'"
matches "$seen_session" "$UUID" ||
    finish unsafe 20 "the header does not show exactly one session id"
[ "$NEW" = yes ] || [ "$seen_session" = "$session" ] ||
    finish unsafe 20 "Codex answered in a different session"

session="$seen_session"

# Not the reason that allows a restart: whoever stopped the call wanted it to end.
[ "$interrupted" = no ] || finish failed 30 "the call was interrupted (Codex exit code $codex_rc)"
[ "$codex_rc" -eq 0 ] || finish failed 30 "Codex exit code $codex_rc"
[ -f "$UNCHECKED" ] || finish failed 30 "no reply file"
grep -q '[^[:space:]]' "$UNCHECKED" || finish failed 30 "empty reply"

verdict="$(grep -v '^[[:space:]]*$' "$UNCHECKED" | tail -n 1)"
verdict=${verdict%$'\r'} # a CRLF line end
verdict_ok=no
[ "$(grep -c '^VERDICT:' "$UNCHECKED")" -eq 1 ] &&
    matches "$verdict" 'VERDICT: (AGREEMENT|DISPUTE REMAINS)' && verdict_ok=yes

# Save before reporting, so that a malformed first verdict can be corrected.
pending_retry=no
[ "$verdict_ok" = yes ] || [ "$TYPE" = retry ] || pending_retry=yes
save_state || finish failed 30 "cannot save the session state"

[ "$verdict_ok" = yes ] || [ "$TYPE" = round ] ||
    finish failed 30 "the verdict is still malformed after one retry"

mv "$UNCHECKED" "$REPLY" || finish failed 30 "cannot save the reply"
echo "reply: $REPLY"
if [ "$verdict_ok" = no ]; then
    finish retry-verdict 10 "the reply does not end with exactly one valid verdict line"
fi
echo "verdict: ${verdict#VERDICT: }"
finish ok 0
