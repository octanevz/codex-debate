#!/usr/bin/env bash
# Measure whether the codex-debate skill triggers (is invoked) for
# representative prompts. Compliance scenarios test behavior after invocation;
# this suite tests routing: each case runs N fresh headless sessions and checks
# the session transcript for a skill invocation. Nothing real executes:
# `--tools` limits the built-in tools to Skill and Read, and
# `--strict-mcp-config` with `--disallowedTools 'mcp__*'` keeps MCP tools out.
# A session started with these flags lists only Read and Skill (checked with
# Claude Code 2.1.358; without them it also listed the user's MCP tools).
# Usage: run.sh [case ...] [--reps N] [--model M]
#   cases default to every directory under cases/; expectation is the case's
#   `expect` file: "trigger" or "no-trigger".
# An installed copy of the plugin is switched off for the test sessions, since
# its name would match the marker below and hide a routing failure.
# Routing is probabilistic, so from 3 reps on each direction tolerates one
# contrary rep: trigger passes at >= REPS-1 hits, no-trigger at <= 1 hit. With
# 1 or 2 reps that tolerance would pass every outcome, so none is given.
# The default model is Opus, which the skill is designed for. Calibration, on
# Sonnet: the ungated description triggered delegation prompts at ~60%
# (3/5 recorded baseline); the gated one measures 0-10%. The thresholds
# separate those rates; they are not a guarantee of deterministic routing.
# A rep counts only if its session ran: if claude fails or leaves no
# transcript, the rep is broken and its case fails, whatever it expects.
set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
SKILL_MARKER='Launching skill: codex-debate'
PROJECTS="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects"
unset CLAUDE_CODE_PROJECT_DIR_NAME # it would replace the name of the transcript folder
REPS=5
MODEL="opus"
CASES=()
usage() {
    echo "usage: run.sh [case ...] [--reps N] [--model M]" >&2
    exit 2
}
while [ $# -gt 0 ]; do
    case "$1" in
        --reps | --model)
            [ $# -ge 2 ] || usage
            if [ "$1" = --reps ]; then REPS="$2"; else MODEL="$2"; fi
            shift
            ;;
        -*) usage ;;
        *) CASES+=("$1") ;;
    esac
    shift
done
case "$REPS" in
    "" | *[!0-9]* | 0*)
        echo "--reps needs a whole number from 1 on" >&2
        exit 2
        ;;
esac
TOLERANCE=1
[ "$REPS" -ge 3 ] || TOLERANCE=0

# The agent loads the skill from the personal skills folder. It must be this
# checkout's copy, or the run says nothing about the files next to this script.
want="$(cd "$HERE/../../plugins/codex-debate/skills/codex-debate" && pwd -P)"
have="$(cd "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills/codex-debate" 2> /dev/null && pwd -P)" || have=""
if [ "$have" != "$want" ]; then
    echo "the skill under test is '${have:-not installed}', not '$want'; see CONTRIBUTING.md, Development setup" >&2
    exit 2
fi
if [ "${#CASES[@]}" -eq 0 ]; then
    for d in "$HERE"/cases/*/; do CASES+=("$(basename "$d")"); done
fi

has_transcript() { # has_transcript <project directory>
    set -- "$1"/*.jsonl
    [ -s "$1" ]
}

overall=0
for c in "${CASES[@]}"; do
    CDIR="$HERE/cases/$c"
    if [ ! -f "$CDIR/prompt.md" ] || [ ! -f "$CDIR/expect" ]; then
        echo "FAIL - $c: missing prompt.md or expect"
        overall=1
        continue
    fi
    expect=$(cat "$CDIR/expect")
    case "$expect" in
        trigger | no-trigger) ;;
        *)
            echo "FAIL - $c: bad expect value '$expect'"
            overall=1
            continue
            ;;
    esac
    hits=0
    broken=0
    for _ in $(seq 1 "$REPS"); do
        # Cleanup deletes only the path that mktemp returned. An empty path
        # must end the rep: `cd ""` succeeds, so the caller's directory would
        # become the work directory and then be deleted.
        # Below /tmp, so that the name of the transcript folder is predictable.
        TMP="$(mktemp -d /tmp/tmp.XXXXXXXXXX)" || TMP=""
        if [ -z "$TMP" ] || [ ! -d "$TMP" ]; then
            broken=$((broken + 1))
            echo "       $c: cannot create a temporary directory"
            continue
        fi
        WD="$(cd "$TMP" && pwd -P)" || WD="" # the transcript folder is named after the real path
        if [ -z "$WD" ]; then
            broken=$((broken + 1))
            echo "       $c: cannot resolve $TMP"
            rm -rf "$TMP"
            continue
        fi
        [ -d "$CDIR/work" ] && cp -r "$CDIR/work/." "$WD/"
        # --tools limits the built-in tools that exist; --allowedTools lets
        # them run without a permission prompt.
        (cd "$WD" && claude -p "$(cat "$CDIR/prompt.md")" \
            --model "$MODEL" --tools 'Skill,Read' --allowedTools 'Skill,Read' \
            --strict-mcp-config --disallowedTools 'mcp__*' \
            --settings '{"enabledPlugins":{"codex-debate@octanevz":false}}' \
            > out.md 2> err.txt)
        rc=$?
        slug=$(printf '%s' "$WD" | tr -c 'a-zA-Z0-9' '-')
        if [ "$rc" -ne 0 ]; then
            broken=$((broken + 1))
            echo "       $c: claude exited with $rc: $(tail -n 1 "$WD/err.txt" 2> /dev/null)"
        elif ! has_transcript "$PROJECTS/$slug"; then
            broken=$((broken + 1))
            echo "       $c: no transcript in $PROJECTS/$slug"
        else
            # Without -q, which would hide that a file could not be read.
            grep -rF "$SKILL_MARKER" "$PROJECTS/$slug/" > /dev/null
            case $? in
                0) hits=$((hits + 1)) ;;
                1) ;;
                *)
                    broken=$((broken + 1))
                    echo "       $c: cannot read every transcript in $PROJECTS/$slug"
                    ;;
            esac
        fi
        rm -rf "$TMP"
    done
    if [ "$broken" -gt 0 ]; then
        ok=0
    elif [ "$expect" = trigger ]; then
        [ "$hits" -ge $((REPS - TOLERANCE)) ] && ok=1 || ok=0
    else
        [ "$hits" -le "$TOLERANCE" ] && ok=1 || ok=0
    fi
    if [ "$ok" = 1 ]; then
        echo "ok   - $c: $hits/$REPS invoked (expect $expect)"
    else
        echo "FAIL - $c: $hits/$REPS invoked, $broken broken (expect $expect)"
        overall=1
    fi
done
exit "$overall"
