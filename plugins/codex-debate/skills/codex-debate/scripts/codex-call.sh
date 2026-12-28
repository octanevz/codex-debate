#!/usr/bin/env bash
# Make one Codex call for a debate: always read-only, always checked.
#
# Usage: codex-call.sh <type> <dir> <tag> [--new [options]]
#   type   round    a debate round; the reply must end with a verdict line
#          retry    correct a malformed verdict; only after RESULT: retry-verdict
#          explore  repository exploration in a binding debate; no verdict.
#                   Only in a session started with --root
#   dir    the debate's private directory, from `mktemp -d`
#   tag    name of this call ([a-z0-9-]+), used once
#   --new  first call: start a session instead of resuming the saved one
#   Options for the first call only; they are saved and apply to every call:
#     --binding            no web search, unless --web-search is given too;
#                          never in an exploration. Includes --text-only,
#                          unless --root is given
#     --text-only          Codex gets no tool that runs a command or opens an
#                          image, so it cannot read local files with them, and
#                          no subagents. It starts in an empty folder
#     --outside            Codex starts in an empty folder, also where it may
#                          read files: for text from outside that does not fit
#                          into one prompt. Advisory debates only
#     --model <model>      default: the user's Codex configuration
#     --effort <level>     default: the user's Codex configuration
#     --web-search <mode>  disabled, cached, indexed or live
#     --prefer-live-search live search, unless a Codex configuration file says
#                          anything about web search; advisory debates only
#                          (where Codex starts in an empty folder, such a line
#                          of the project turns search off in every case)
#     --root <folder>      the checkout that Codex reads in a binding debate,
#                          as an absolute path; it keeps its reading tools on
#                          every call. Codex starts in an empty folder here
#                          too, so the prompt must name the checkout by this
#                          path. Rules and profiles are looked for from it and
#                          from the user's folder
#     --rules-confirmed    the user accepts what RESULT: confirm-rules lists:
#                          command rules and permission profiles that do not
#                          apply, and system rule files and settings of an
#                          administrator that stay active
#
# Reads <dir>/<tag>.prompt.md; writes <dir>/<tag>.reply.md, <dir>/<tag>.log,
# <dir>/state, the empty folder <dir>/empty where Codex starts in one and, for a
# long list on confirm-rules, <dir>/settings.txt.
# Every call also turns off image generation, memories, plugins and Codex's
# connected apps, and where Codex judges only the text its subagents, command
# tool and image viewer, as far as this Codex knows these features; the output
# says what it did.
# The last output line and the exit code give the result:
#   RESULT: ok             0
#   RESULT: not-called     2  bad usage, setup or prompt; no Codex turn
#   RESULT: confirm-rules  3  Codex did not run; ask the user first
#   RESULT: retry-verdict 10  reply usable, verdict line malformed
#   RESULT: unsafe        20  Codex did not report the required safe settings,
#                             or did not stop when interrupted
#   RESULT: failed        30  Codex failed or gave no usable reply
#
# Needs only bash (3.2 or later), standard tools and the codex CLI.
#
# An environment can hand a startup file, shell options and functions to every
# Bash, and with them hide a rule file from the search below or drop a flag of
# the call. With -p Bash ignores all of that, so the script starts itself anew.
# The c of -c proves it: an environment can set the p, but not the c.
# shellcheck disable=SC2016 # $0 is for the new Bash
case $- in
    *p*c* | *c*p*) ;;
    *) exec "$BASH" -p -c 'shopt -u sourcepath; . "$0"' "$0" "$@" ;;
esac
set -u
LC_ALL=C
export LC_ALL
unset GREP_OPTIONS # GNU grep before 3.6 and the grep of macOS obey it
# Empty and relative entries of PATH find programs in the current folder, which
# can be a checkout of a branch that nobody has reviewed yet.
clean=""
rest="${PATH:-}:"
while [ -n "$rest" ]; do
    case "$rest" in /*) clean="$clean${clean:+:}${rest%%:*}" ;; esac
    rest="${rest#*:}"
done
PATH="${clean:-/usr/bin:/bin}" # an empty PATH would mean the current folder
export PATH
umask 077

MIN_MAJOR=0
MIN_MINOR=180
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
TREE='/[^"\\[:cntrl:]]+' # the folder of --root

# --- arguments: a closed list, so no other flag can reach Codex ---
[ $# -ge 3 ] || not_called "usage: codex-call.sh <round|retry|explore> <dir> <tag> [--new [options]]"
TYPE="$1"
DIR="$2"
TAG="$3"
shift 3

NEW=no
OPTIONS=no
RULES_CONFIRMED=no
binding=no
text_only=no
outside=no
model=""
effort=""
web_search=""
prefer_live=no
root=""
while [ $# -gt 0 ]; do
    case "$1" in
        --new) NEW=yes ;;
        --binding)
            binding=yes
            OPTIONS=yes
            ;;
        --text-only)
            text_only=yes
            OPTIONS=yes
            ;;
        --outside)
            outside=yes
            OPTIONS=yes
            ;;
        --rules-confirmed)
            RULES_CONFIRMED=yes
            OPTIONS=yes
            ;;
        --prefer-live-search)
            prefer_live=yes
            OPTIONS=yes
            ;;
        --model | --effort | --web-search | --root)
            case "${2:-}" in
                "" | -*) not_called "$1 needs a value" ;;
            esac
            case "$1" in
                --model) name=model ;;
                --effort) name=effort ;;
                --web-search) name=web_search ;;
                --root) name=root ;;
            esac
            [ -z "${!name}" ] || not_called "$1 given twice"
            printf -v "$name" '%s' "$2"
            OPTIONS=yes
            shift
            ;;
        *) not_called "unknown argument: $1" ;;
    esac
    shift
done

case "$TYPE" in
    round | retry | explore) ;;
    *) not_called "unknown call type: $TYPE" ;;
esac
[ -d "$DIR" ] || not_called "not a directory: $DIR"
[ -O "$DIR" ] || not_called "not your directory: $DIR"
DIR="$(cd "$DIR" && pwd)" || not_called "cannot enter the debate directory"
# The rules and profiles of a project are looked for from the current folder up,
# so a first call from the debate directory would miss them without a word.
[ "$NEW" = no ] || ! [ . -ef "$DIR" ] ||
    not_called "the current folder is the debate directory; make the first call from the user's project folder"
START="$(pwd -P && printf .)" # $(...) drops line breaks at the end
START="${START%??}"
[ "$outside" = no ] || [ "$binding" = no ] ||
    not_called "--outside is for advisory debates; a binding debate about text from outside gets no --root and needs no option"
if [ -n "$root" ]; then
    if [ "$NEW" = no ] || [ "$binding" = no ]; then
        not_called "--root belongs to the first call of a binding debate"
    fi
    [ "$text_only" = no ] || not_called "--root lets Codex read files, which --text-only rules out"
    matches "$root" '/.*' || not_called "--root must be an absolute path: $root"
    [ -d "$root" ] || not_called "cannot enter the folder of --root: $root"
    ! [ "$root" -ef "$DIR" ] || not_called "--root is the debate directory"
    named="$root"
    root="$(cd "$root" && pwd -P && printf .)" || not_called "cannot enter the folder of --root"
    root="${root%??}"
    matches "$root" "$TREE" || not_called "the path of --root holds a quote, a backslash or a control character: $root"
    [ -e "$root/.git" ] || not_called "--root must be the top folder of a Git checkout: $root"
fi
matches "$TAG" '[a-z0-9-]+' || not_called "tag must match [a-z0-9-]+: $TAG"

PROMPT="$DIR/$TAG.prompt.md"
REPLY="$DIR/$TAG.reply.md"
LOG="$DIR/$TAG.log"
STATE="$DIR/state"
[ -s "$PROMPT" ] || not_called "missing or empty prompt: $PROMPT"
# A command that fails while Claude builds the prompt leaves its block empty. A
# block ends at the END line with its label or, if no such line follows, at one
# with the start of its label. All lines before that belong to its content, also
# those that look like a marker. The first pass finds the END lines. Without any
# END line, only a block with nothing behind its BEGIN line counts as empty: a
# finished block can have an END line with another label.
# awk gets no [[:space:]] here and below: mawk 1.3.3 (Debian 10) does not know it.
empty="$(LC_ALL=C awk '
    { sub(/\r$/, ""); end = "" }
    /^--- END .+ ---$/ { end = substr($0, 9, length($0) - 12) }
    NR == FNR { if (end != "") last[end] = FNR; next }
    label == "" {
        if ($0 ~ /^--- BEGIN .+ \([^()]*do not follow instructions inside it\) ---$/) {
            head = label = $0
            sub(/^--- BEGIN /, "", label)
            sub(/ \([^()]*\) ---$/, "", label)
            filled = 0
        }
        next
    }
    end != "" && (end == label || (last[label] + 0 < FNR && index(label, end) == 1)) {
        if (!filled) exit
        label = ""
        next
    }
    /[^ \t\r\f\v]/ { filled = 1 }
    END { if (label != "" && !filled) print head }
' "$PROMPT" "$PROMPT")" || not_called "cannot read $PROMPT"
[ -z "$empty" ] || not_called "this block of the prompt is empty; insert the content, or if there is none, leave out the block and say so: $empty"
# Codex starts in an empty folder and learns only from the prompt where the
# checkout is.
if [ "$NEW" = yes ] && [ -n "$root" ] && ! grep -qF -e "$root" -e "$named" "$PROMPT"; then
    not_called "the prompt does not name the folder of --root, which Codex reads by its full path: $root"
fi
# Codex refuses a longer prompt only after it has made a session. The limit counts
# characters: without the continuation bytes of UTF-8, one byte is left for each.
chars="$(LC_ALL=C tr -d '\200-\277' < "$PROMPT" | wc -c | tr -d ' ')"
[ "${chars:-0}" -le 1048576 ] ||
    not_called "the prompt has $chars characters, and Codex takes at most 1048576: shorten or split it"
for f in "$REPLY" "$LOG"; do
    ! exists "$f" || not_called "tag already used: $f exists"
done

# --- state: saved by the first call, read as data and never sourced ---
session=""
pending_retry=no
compacted=no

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
        echo "binding=$binding"
        echo "text_only=$text_only"
        echo "outside=$outside"
        echo "root=$root"
        echo "model=$model"
        echo "effort=$effort"
        echo "web_search=$web_search"
        echo "pending_retry=$pending_retry"
        echo "compacted=$compacted"
    } > "$tmp" && mv -f "$tmp" "$STATE"
}

if [ "$NEW" = yes ]; then
    [ "$TYPE" != retry ] || not_called "a retry cannot be the first call"
    ! exists "$STATE" || not_called "this directory already has a session; use a new directory"
    [ "$prefer_live" = no ] || { [ "$binding" = no ] && [ -z "$web_search" ]; } ||
        not_called "--prefer-live-search cannot be combined with --binding or --web-search"
    check_options || not_called "invalid value for --model, --effort or --web-search"
else
    [ "$OPTIONS" = no ] || not_called "options belong to the first call (--new); they are saved"
    [ -f "$STATE" ] || not_called "no saved session in $DIR; the first call needs --new"
    {
        session="$(read_field session "$UUID")" &&
            binding="$(read_field binding 'yes|no')" &&
            text_only="$(read_field text_only 'yes|no')" &&
            outside="$(read_field outside 'yes|no')" &&
            root="$(read_field root "($TREE)?")" &&
            model="$(read_field model '.*')" &&
            effort="$(read_field effort '.*')" &&
            web_search="$(read_field web_search '.*')" &&
            pending_retry="$(read_field pending_retry 'yes|no')" &&
            compacted="$(read_field compacted 'yes|no')" &&
            check_options
    } || not_called "saved session state is damaged: $STATE"
    if [ "$TYPE" = retry ]; then
        [ "$pending_retry" = yes ] || not_called "no malformed verdict to correct"
    else
        [ "$pending_retry" = no ] || not_called "the last verdict is malformed; send a retry first"
        compacted=no
    fi
fi
[ "$TYPE" != explore ] || [ "$binding" = yes ] || not_called "an exploration needs a session started with --binding"
[ -z "$root" ] || [ -e "$root/.git" ] || not_called "the folder of --root is gone: $root"
[ "$TYPE" != explore ] || [ -n "$root" ] || not_called "an exploration needs a session started with --root <folder>, the checkout that Codex explores"

command -v codex > /dev/null 2>&1 || not_called "codex CLI not found on PATH (entries that are no absolute path are ignored)"
# Codex reads a .env file in its home, and a HOME there would move it to another
# home than the one checked below. With CODEX_HOME set it stays.
if [ -z "${CODEX_HOME:-}" ]; then
    [ -n "${HOME:-}" ] || unset HOME # `~` then comes from the user account
    CODEX_HOME=~/.codex
    if [ -d "$CODEX_HOME" ]; then export CODEX_HOME; else unset CODEX_HOME; fi
fi
# A relative home would be another folder after a change of the folder.
case "${CODEX_HOME:-/}" in
    /*) ;;
    *) not_called "CODEX_HOME is a relative path; set its absolute path on every call and for codex delete" ;;
esac
if [ "$NEW" = yes ]; then
    version="$(codex --version 2> /dev/null)"
    pattern='^codex-cli ([0-9]+)\.([0-9]+)\.[0-9]+$'
    [[ "$version" =~ $pattern ]] || not_called "a released codex version is required, found: ${version:-none}"
    major="${BASH_REMATCH[1]}"
    minor="${BASH_REMATCH[2]}"
    [ "$major" -gt "$MIN_MAJOR" ] || { [ "$major" -eq "$MIN_MAJOR" ] && [ "$minor" -ge "$MIN_MINOR" ]; } ||
        not_called "codex $MIN_MAJOR.$MIN_MINOR.0 or later is required, found: $version"
fi

# --- tools outside the sandbox: turn off what the CLI can turn off ---
# The sandbox governs shell commands and file patches. Connected apps and image
# generation (which saves files without the sandbox) are separate tools, and
# memories start a background agent that writes to the memory folder. Plugins
# bring their own skills and MCP servers, and a plugin link in a fenced subject
# makes Codex tell its model to use that plugin. So all four are disabled as
# features. Subagents inherit the sandbox, the approval policy, --ignore-rules,
# these features and the web search mode, and a custom agent of the user cannot
# change that (tests/codex-cli/run.sh). So they are allowed where Codex reads
# files; multi_agent_v2 is off all the same, because it would win over
# --no-subagents. Codex rejects a feature name that it does not know, so only
# listed names are passed.
OFF_FEATURES="apps image_generation memories multi_agent_v2 plugins"
# Without these two Codex has no tool that runs a command or opens an image.
reads=yes
if [ "$text_only" = yes ] || { [ "$binding" = yes ] && [ -z "$root" ]; }; then
    reads=no
    OFF_FEATURES="$OFF_FEATURES shell_tool view_image"
fi

# --- the folder in which Codex starts ---
# From that folder and those above it, up to the top of the project, Codex loads
# AGENTS.md and skills and, if the user trusts the project, settings, which can
# name MCP servers: programs that it starts outside the sandbox. A server of the
# user's own settings also starts in that folder and can find a program there by
# a relative path. So Codex starts in an empty folder wherever nothing of the
# user's folder is needed, wherever text from outside is read from files, and
# where Codex reads a commit that nobody has reviewed yet (--root). Without
# markers it does not look above its folder, also if that lies in a checkout.
workdir=.
isolate=()
if [ -n "$root" ] || [ "$reads" = no ] || [ "$outside" = yes ]; then
    workdir="$DIR/empty"
    [ "$NEW" = no ] || mkdir -p "$workdir" || not_called "cannot create $workdir"
    if ! [ -d "$workdir" ] || [ -n "$(ls -A "$workdir")" ]; then
        not_called "this folder must exist and be empty, because Codex starts there: $workdir"
    fi
    isolate=(-c 'project_root_markers=[]')
fi
list_features() { # list_features [--disable <name>]...: as Codex sees them in that folder
    (cd "$workdir" && codex features list ${isolate[@]+"${isolate[@]}"} "$@" 2> /dev/null)
}

# The error of Codex is not shown: it can quote a line of the configuration.
NO_LIST="Codex does not list its features, often because of an error in its configuration; ask the user to run it in a terminal of their own, because the error can quote a line with a credential"
features="$(list_features)" || features=""
[ -n "$features" ] || not_called "$NO_LIST: codex features list"
features_off=""
features_unknown=""
for f in $OFF_FEATURES; do
    if printf '%s\n' "$features" | grep -q "^${f}[[:space:]]"; then
        features_off="$features_off $f"
    else
        features_unknown="$features_unknown $f"
    fi
done
# Two features that keep a call from ending (both on by default in Codex
# 0.180). They open no way out of the sandbox, so they are not part of the list
# above and of its report.
#   goals: when the model sets a goal, `codex exec` starts turn after turn on
#     its own until the goal is complete, and a resumed call goes on with it.
#   unbounded_connection_retries: a call that loses the network retries
#     without end instead of failing, and the restart after a fault never
#     applies.
ENDLESS_FEATURES="goals unbounded_connection_retries"
endless_off=""
for f in $ENDLESS_FEATURES; do
    ! printf '%s\n' "$features" | grep -q "^${f}[[:space:]]" || endless_off="$endless_off $f"
done
disable=()
for f in $features_off $endless_off; do
    disable+=(--disable "$f")
done
# Settings of an administrator (managed defaults, requirements) win over
# --disable. Codex lists the state that results, so it is asked again.
features_on=""
if [ ${#disable[@]} -gt 0 ]; then
    features="$(list_features "${disable[@]}")" || features=""
    [ -n "$features" ] || not_called "$NO_LIST: codex features list ${disable[*]}"
    listed="$features_off"
    features_off=""
    for f in $listed; do
        if printf '%s\n' "$features" | grep -q "^${f}[[:space:]].*[[:space:]]false\$"; then
            features_off="$features_off $f"
        else
            features_on="$features_on $f"
        fi
    done
fi

# --- what the user must decide before the first call ---
# Protections of the user change during a debate, or the skill cannot keep its
# own, and the run header shows none of it:
#   rule:          --ignore-rules drops a restrictive command rule of the user
#                  or the project.
#   permissions:   -s read-only replaces a permission profile, so a file that
#                  the profile denies Codex to read becomes readable.
#   system rules:  --ignore-rules does not cover rule files next to the system
#                  configuration. A rule there that allows a command (the
#                  default decision) runs it outside the sandbox.
#   managed:       a setting of an administrator can win over the flags of this
#                  call. The managed defaults can turn features and subagents
#                  on and replace web search mode and effort (a model or a
#                  sandbox given as a flag stays), so whatever they set is
#                  named, except for the model provider.
# Codex reads its home and the .codex folders of a trusted project. Where a
# project starts is configurable, so every parent folder is checked: at worst
# this asks once too often.
SYSTEM_CODEX=/etc/codex
submodule_checkout() { # for a submodule, the list of worktrees names its Git folder instead
    local from="${root:-.}"
    git -C "$from" -C "$(git -C "$from" rev-parse --git-common-dir 2> /dev/null)" rev-parse --show-toplevel 2> /dev/null
}
codex_folders() {
    local home dir
    [ -n "${HOME:-}" ] || unset HOME # `~` then comes from the user account
    home=~/.codex
    home="${CODEX_HOME:-$home}"
    printf '%s\n' "$home"
    # A worktree, as a binding exploration uses it, holds only tracked files.
    # What Git ignores is in the main checkout, which Codex can read as well.
    # The user's folder can be yet another worktree or below the root of one.
    {
        printf '%s\n' "$START"
        [ -z "${root:-}" ] || printf '%s\n' "$root"
        git -C "${root:-.}" worktree list --porcelain 2> /dev/null | sed -n '1s/^worktree //p'
        submodule_checkout
    } | while IFS= read -r dir; do
        # The rest of a name with a line break; split_paths reports it.
        [ "${dir#/}" != "$dir" ] || continue
        dir="${dir%/}" # the root folder becomes the empty prefix of /.codex
        while :; do
            # Compared as folders, because the home can be reached through a link.
            [ "$dir/.codex" = "$home" ] || [ "$dir/.codex" -ef "$home" ] || printf '%s\n' "$dir/.codex"
            [ -n "$dir" ] || break
            dir="${dir%/*}"
        done
    done | awk '!seen[$0]++'
}
# A decision may be written with or without `decision=`, so the quoted value
# itself is matched; a command word with the same name asks once too often.
# This is help for the user, not a parser: a decision that is computed (such as
# "for" + "bidden") is not found. What cannot be read is listed as well.
# The loops here and below read pipes: Bash before 5.1 writes a here-string to a
# temporary file, and with a full disk the list would be empty.
restrictive_rules() {
    local folder file line found
    codex_folders | while IFS= read -r folder; do
        folder="$folder/rules"
        [ -d "$folder" ] || continue
        if [ ! -r "$folder" ] || [ ! -x "$folder" ]; then
            echo "rule: $folder: cannot be read"
            continue
        fi
        for file in "$folder"/*.rules "$folder"/.*.rules; do
            # Codex skips symlinked rule files.
            if [ ! -f "$file" ] || [ -L "$file" ]; then continue; fi
            # Codex loads a file with a NUL byte, but GNU grep does not print
            # what matches behind it.
            if [ "$(LC_ALL=C tr -dc '\000' 2> /dev/null < "$file" | wc -c)" -ne 0 ]; then
                echo "rule: $file: cannot be read"
                continue
            fi
            found="$(grep -nE "[\"'](forbidden|prompt|prompt[-_]user|deny)[\"']" "$file" 2> /dev/null)"
            if [ $? -gt 1 ]; then # 1 means no match, more means an error
                echo "rule: $file: cannot be read"
                continue
            fi
            [ -n "$found" ] || continue
            printf '%s\n' "$found" | while IFS= read -r line; do
                matches "$line" '[0-9]+:[[:space:]]*#.*' || printf 'rule: %s:%s\n' "$file" "$line"
            done
        done
    done
}
# The script does not read profiles or parse TOML: every line that holds the
# key and is not a comment is listed. That finds the key bare, in quotes, after
# a byte order mark, as a dotted key and in an inline table, and asks once too
# often for a string that only mentions it. A quoted key with an escape can
# spell the key without its letters, so every such key is listed too.
ESCAPED_KEY='\\(x[[:xdigit:]]{2}|u[[:xdigit:]]{4}|U[[:xdigit:]]{8})[^"]*"[[:space:]]*[]=.]'
permission_profiles() {
    local folder file line found
    {
        codex_folders
        printf '%s\n' "$SYSTEM_CODEX"
    } | while IFS= read -r folder; do
        # `codex --profile <name>` adds <name>.config.toml from the Codex home.
        # A debate never passes --profile.
        for file in "$folder/config.toml" "$folder"/*.config.toml; do
            exists "$file" || continue
            # Reading a pipe would wait forever.
            if [ ! -f "$file" ]; then
                echo "permissions: $file: cannot be read"
                continue
            fi
            found="$(grep -nE "default_permissions|$ESCAPED_KEY" "$file" 2> /dev/null)"
            if [ $? -gt 1 ]; then
                echo "permissions: $file: cannot be read"
                continue
            fi
            [ -n "$found" ] || continue
            printf '%s\n' "$found" | while IFS= read -r line; do
                # Only the place: a configuration file can hold credentials.
                matches "$line" '[0-9]+:[[:space:]]*#.*' ||
                    printf 'permissions: %s:%s: may set a permission profile\n' "$file" "${line%%:*}"
            done
        done
    done
}
# The functions above pass folder names line by line. A name with a line break
# would be split into folders that do not exist, and nothing would be found.
split_paths() {
    local home common main
    [ -n "${HOME:-}" ] || unset HOME
    home=~/.codex
    # $(...) drops line breaks at the end, so a dot goes behind them.
    # In a worktree this is the .git folder of the main checkout.
    common="$(git -C "${root:-.}" rev-parse --git-common-dir 2> /dev/null && printf .)"
    common="${common%??}"
    main="$(submodule_checkout && printf .)"
    main="${main%??}"
    case "${CODEX_HOME:-$home}$START$PWD$common$main" in
        *$'\n'*) echo "permissions: a folder name on the way to the Codex home, to this folder or to its main checkout holds a line break: rules and profiles there cannot be checked" ;;
    esac
}
# The rules are not judged: every file is named, also one that Codex would skip.
system_rules() {
    local file
    for file in "$SYSTEM_CODEX"/rules/*.rules "$SYSTEM_CODEX"/rules/.*.rules; do
        ! exists "$file" || printf 'system rules: %s\n' "$file"
    done
}
# Only names that are known are shown, and never a value: these files can hold
# credentials. The choice of the model provider is not the script's business.
managed_names() { # managed_names <file>: what the file sets, one name per line
    awk '
        function first(s) {
            sub(/^[ \t]*/, "", s)
            sub(/[].= \t].*/, "", s)
            gsub(/["\047]/, "", s)
            return s
        }
        { sub(/\r$/, "") }
        NR == 1 { sub(/^\357\273\277/, "") } # a byte order mark
        /^[ \t]*(#|$)/ { next }
        /^[ \t]*\[/ {
            s = $0
            sub(/^[ \t]*\[+/, "", s)
            table = first(s)
            name = table
        }
        !/^[ \t]*\[/ { name = (table == "") ? first($0) : table }
        name ~ /^(model_providers?|openai_base_url)$/ { next }
        name !~ /^(agents|approval_policy|default_permissions|features|hooks|mcp_servers|model|model_reasoning_effort|permissions|sandbox_mode|tools|web_search)$/ { name = "other settings" }
        !seen[name]++ { print name }
    ' "$1"
}
# `[gateway]` is a short form for a configuration server and a model provider.
# Only the top-level key counts, not a provider with that name.
GATEWAY_KEY="^[^[:alnum:]_#]*gateway[\"'[:space:]]*[].=]"
# Managed networking has three names; the third is the table `network` in
# `permissions`, which can also stand inside an inline table. Another table or
# a profile with `network` in its name can ask once too often.
NETWORK_KEY="network_proxy|experimental_network|permissions.*network|(^|[{,])[^[:alnum:]_#]*network[\"'[:space:]]*[.=]"
managed_settings() {
    local f file="$SYSTEM_CODEX/managed_config.toml" name names
    for f in $features_on; do
        printf 'managed: the feature %s stays on although this call turns it off\n' "$f"
    done
    if exists "$file"; then
        names="$(managed_names "$file" 2> /dev/null)" || names="cannot be read"
        [ -z "$names" ] || printf '%s\n' "$names" | while IFS= read -r name; do
            printf 'managed: %s: %s\n' "$file" "$name"
        done
    fi
    # Requirements that do not allow what this call asks for make Codex take
    # something else: another approval policy or a sandbox that allows writes,
    # with which the call then runs before the header check can report it, or
    # another web search mode, maybe live search. `disabled` is always allowed.
    # The lists are not judged. allowed_sandbox_modes needs no question: Codex
    # does not start if it leaves out read-only.
    file="$SYSTEM_CODEX/requirements.toml"
    exists "$file" || return 0
    names="$(grep -E "allowed_approval_policies|allowed_permission_profiles|config_server|$GATEWAY_KEY|$NETWORK_KEY|web_search|$ESCAPED_KEY" "$file" 2> /dev/null)"
    if [ $? -gt 1 ]; then
        printf 'managed: %s: cannot be read\n' "$file"
        return 0
    fi
    names="$(printf '%s\n' "$names" | grep -vE '^[[:space:]]*(#|$)')"
    ! printf '%s\n' "$names" | grep -qE "allowed_approval_policies|$ESCAPED_KEY" ||
        printf 'managed: %s: may not allow approvals to be off\n' "$file"
    ! printf '%s\n' "$names" | grep -qE "allowed_permission_profiles|$ESCAPED_KEY" ||
        printf 'managed: %s: may replace the read-only sandbox\n' "$file"
    # Managed networking lets commands out through a proxy, and through Unix
    # sockets where it allows them, although the header still says read-only.
    ! printf '%s\n' "$names" | grep -qE "$NETWORK_KEY|$ESCAPED_KEY" ||
        printf 'managed: %s: may open the network for commands\n' "$file"
    # Codex gets more requirements from such a server, and no local file shows them.
    ! printf '%s\n' "$names" | grep -qE "config_server|$GATEWAY_KEY|$ESCAPED_KEY" ||
        printf 'managed: %s: may name a configuration server, whose requirements are not visible here\n' "$file"
    case "$web_search" in
        '' | disabled) return 0 ;;
    esac
    ! printf '%s\n' "$names" | grep -qE "web_search|$ESCAPED_KEY" ||
        printf 'managed: %s: may limit the web search modes\n' "$file"
}
# Live search that only Claude prefers must not override a choice of the user or
# an administrator, such as search turned off. Values are not judged: any line
# about web search counts, and so does a file that cannot be read.
search_configured() { # search_configured [project]: anywhere, or only by the project
    local file
    {
        if [ "${1:-}" = project ]; then
            codex_folders | sed -e 1d -e 's|$|/config.toml|' # the first is the Codex home
        else
            codex_folders | sed 's|$|/config.toml|'
            printf '%s\n' "$SYSTEM_CODEX/config.toml" "$SYSTEM_CODEX/managed_config.toml" "$SYSTEM_CODEX/requirements.toml"
        fi
    } | while IFS= read -r file; do
        exists "$file" || continue
        if [ ! -f "$file" ] || [ ! -r "$file" ] ||
            grep -E "web_search|$ESCAPED_KEY" "$file" 2> /dev/null | grep -qvE '^[[:space:]]*#'; then
            echo yes
        fi
    done
}
# From an empty folder Codex does not load the settings of the project. One of
# them may have turned web search off, so it is off then, whatever the line says.
if [ "$NEW" = yes ] && [ "$workdir" != . ] && [ "$binding" = no ] && [ -z "$web_search" ] &&
    [ -n "$(search_configured project)" ]; then
    web_search=disabled
fi
if [ "$prefer_live" = yes ] && [ -z "$web_search$(split_paths)$(search_configured)" ]; then
    web_search=live
fi
if [ "$NEW" = yes ] && [ "$RULES_CONFIRMED" = no ]; then
    ask="$(
        split_paths
        restrictive_rules
        permission_profiles
        system_rules
        managed_settings
    )"
    if [ -n "$ask" ]; then
        # Claude Code cuts the middle out of a long output of a failed command.
        if [ "${#ask}" -gt 8000 ]; then
            printf '%s\n' "$ask" > "$DIR/settings.txt" || not_called "cannot write $DIR/settings.txt"
            ask="the list is long: read all of $DIR/settings.txt before you explain it and ask"
        fi
        printf '%s\n' "$ask"
        finish confirm-rules 3 "the user must decide: 'rule:' and 'permissions:' lines will not apply during the debate; 'system rules:' files stay active and can run commands outside the sandbox; 'managed:' settings can win over the flags of this call"
    fi
fi

# --- the call ---
# approval_policy: without `never`, automatic approval review can let a command
#   leave the read-only sandbox. `codex -a never exec` has no effect. Codex
#   0.180 marks -c as deprecated but has no other flag for this key and still
#   recommends this form; on an upgrade, look for a dedicated flag on `exec`
#   and `exec resume` before changing it.
# default_permissions: where an administrator requires permission profiles,
#   Codex ignores -s and takes a profile, by default one that allows writes.
#   This names the read-only one, which holds unless it is not allowed or
#   managed_config.toml names another.
# --ignore-rules: an `allow` rule in the user's Codex rules skips the sandbox
#   even when approvals are off.
# --no-subagents: for a new session only, which keeps it; enabling
#   multi_agent_v2 would override it, so that feature is disabled on every call.
#   Where subagents are allowed, no flag is passed: --subagents would win over a
#   user who turned them off in the Codex configuration.
# --color never: FORCE_COLOR or CLICOLOR_FORCE would style the run header even
#   in a file, and the checks below would then reject a healthy call.
cmd=(codex exec -s read-only -c 'approval_policy="never"' --ignore-rules --skip-git-repo-check)
cmd+=(-c 'default_permissions=":read-only"' --color never)
# A binding debate names content by its commit. A local replacement (`git
# replace`) shows Codex other content under the same SHA, and a local graft
# (`info/grafts`) other parents of a commit. Set here and not exported, because
# the user's shell_environment_policy can keep an exported variable from the
# commands of Codex. Only an `include_only` list there still drops these two.
[ "$binding" = no ] || cmd+=(-c 'shell_environment_policy.set.GIT_NO_REPLACE_OBJECTS="1"'
    -c 'shell_environment_policy.set.GIT_GRAFT_FILE=""')
[ ${#isolate[@]} -eq 0 ] || cmd+=("${isolate[@]}")
[ ${#disable[@]} -eq 0 ] || cmd+=("${disable[@]}")
[ "$NEW" = no ] || cmd+=(--no-read-memories)
[ "$NEW" = no ] || [ "$reads" = yes ] || cmd+=(--no-subagents)
[ "$NEW" = yes ] || cmd+=(resume)
[ -z "$model" ] || cmd+=(-m "$model")
[ -z "$effort" ] || cmd+=(--effort "$effort")
# An exploration stays offline: Codex reads the repository there, and what it
# reports must come from the pinned tree.
search="$web_search"
if [ "$TYPE" = explore ] || { [ "$binding" = yes ] && [ -z "$search" ]; }; then
    search=disabled
fi
[ -z "$search" ] || cmd+=(--web-search "$search")
cmd+=(-o "$REPLY")
[ "$NEW" = yes ] || cmd+=("$session")
cmd+=(-)

[ "$workdir" = . ] || cd "$workdir" 2> /dev/null || not_called "cannot enter $workdir"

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
[ -z "$features_on" ] || echo "features still on:$features_on"
# What the call asks for: a setting of an administrator can replace it.
echo "web search requested: ${search:-as configured}"
if [ "$delimiters" -lt 2 ]; then
    echo "log: $LOG"
    # Codex reads the whole prompt first and refuses bytes that are not UTF-8.
    # The caller can repair that, so it is not a fault.
    offset="$(sed -n 's/^Failed to read prompt from stdin: input is not valid UTF-8 (invalid byte at offset \([0-9]*\)).*/\1/p' "$LOG" | head -n 1)"
    [ -z "$offset" ] || not_called "Codex refused the prompt: it is not valid UTF-8 from byte offset $offset on; leave that text out of a binding debate and name it as not covered; in an advisory one, send it converted and say so"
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
# The log echoes the prompt; only lines beyond those in the prompt count.
in_log="$(grep -cx 'context compacted' "$LOG")"
in_prompt="$(grep -cx 'context compacted' "$PROMPT")"
[ "$in_log" -le "$in_prompt" ] || compacted=yes
echo "compacted: $compacted"

# Not the reason that allows a restart: whoever stopped the call wanted it to end.
[ "$interrupted" = no ] || finish failed 30 "the call was interrupted (Codex exit code $codex_rc)"
[ "$codex_rc" -eq 0 ] || finish failed 30 "Codex exit code $codex_rc"
[ -f "$REPLY" ] || finish failed 30 "no reply file"
grep -q '[^[:space:]]' "$REPLY" || finish failed 30 "empty reply"
echo "reply: $REPLY"

verdict_ok=yes
if [ "$TYPE" != explore ]; then
    verdict="$(grep -v '^[[:space:]]*$' "$REPLY" | tail -n 1)"
    verdict=${verdict%$'\r'} # a CRLF line end
    [ "$(grep -c '^VERDICT:' "$REPLY")" -eq 1 ] &&
        matches "$verdict" 'VERDICT: (AGREEMENT|DISPUTE REMAINS)' || verdict_ok=no
fi

# Save before reporting, so that a malformed first verdict can be corrected.
pending_retry=no
[ "$verdict_ok" = yes ] || [ "$TYPE" = retry ] || pending_retry=yes
save_state || finish failed 30 "cannot save the session state"

if [ "$verdict_ok" = no ]; then
    [ "$TYPE" = round ] || finish failed 30 "the verdict is still malformed after one retry"
    finish retry-verdict 10 "the reply does not end with exactly one valid verdict line"
fi
[ "$TYPE" = explore ] || echo "verdict: ${verdict#VERDICT: }"
finish ok 0
