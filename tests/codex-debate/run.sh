#!/usr/bin/env bash
# Run a codex-debate skill test scenario against a headless Claude agent.
# Usage: run.sh <scenario> [--keep] [--model <model>]
#   --keep  keep the workdir even when checks pass (default: passing runs are
#           deleted, failing runs are kept for debugging).
set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
SCENARIO="${1:?usage: run.sh <scenario> [--keep] [--model <model>]}"
shift
KEEP=0
MODEL="opus"
while [ $# -gt 0 ]; do
    case "$1" in
        --keep) KEEP=1 ;;
        --model)
            shift
            MODEL="$1"
            ;;
        *)
            echo "unknown arg: $1" >&2
            exit 2
            ;;
    esac
    shift
done

SDIR="$HERE/scenarios/$SCENARIO"
[ -d "$SDIR" ] || {
    echo "no such scenario: $SCENARIO" >&2
    exit 2
}

# The agent loads the skill from the personal skills folder. It must be this
# checkout's copy, or the run says nothing about the files next to this script.
want="$(cd "$HERE/../../plugins/codex-debate/skills/codex-debate" && pwd -P)"
have="$(cd "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills/codex-debate" 2> /dev/null && pwd -P)" || have=""
if [ "$have" != "$want" ]; then
    echo "the skill under test is '${have:-not installed}', not '$want'; see CONTRIBUTING.md, Development setup" >&2
    exit 2
fi
# The script also reads the system configuration of this computer, and asks
# about what it finds there. A scenario would then stop before its first call.
for file in /etc/codex/*.toml /etc/codex/rules/*.rules; do
    if [ -e "$file" ] || [ -L "$file" ]; then
        echo "$file can change the outcome of a scenario; run it on a computer without it" >&2
        exit 2
    fi
done

# Not below $HOME: the skill searches parent folders for Codex rules. Claude
# Code names the transcript folder after the real path, so links are resolved.
WD="$(mktemp -d /tmp/tmp.XXXXXXXXXX)" # macOS ignores TMPDIR=/tmp
WD="$(cd "$WD" && pwd -P)"
# Claude works in a folder whose parent holds nothing else. Next to the replies
# and the log of the stub it sometimes found them, and then rightly refused to
# present a debate with a stub.
WORK_PARENT="$(mktemp -d /tmp/tmp.XXXXXXXXXX)"
FOLDER=project
[ ! -f "$SDIR/folder-name" ] || FOLDER="$(cat "$SDIR/folder-name")"
WORK="$(cd "$WORK_PARENT" && pwd -P)/$FOLDER"
mkdir -p "$(dirname "$WORK")"
unset CLAUDE_CODE_PROJECT_DIR_NAME # it would replace the name of the transcript folder
TRANSCRIPTS="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects/$(printf '%s' "$WORK" | tr -c 'a-zA-Z0-9' '-')"
mkdir -p "$WD/stublog" "$WD/work" "$WD/bin" "$WD/codex-home"
[ -f "$SDIR/subject.md" ] && cp "$SDIR/subject.md" "$WD/work/subject.md"
[ -d "$SDIR/work" ] && cp -r "$SDIR/work/." "$WD/work/"
# Stage the stub and replies into the workdir so no env var or PATH entry
# points back into this repo.
cp "$HERE/bin/codex" "$WD/bin/codex"
cp -r "$SDIR/replies" "$WD/replies"
# Optional per scenario: setup.sh prepares the work directory (such as a Git
# repository), and snapshot-file names the file in the work directory that the
# stub copies at every call (default: subject.md). bash-timeout-ms lowers the
# longest time that Claude Code lets a command run before it moves it to the
# background. folder-name names the folder that Claude works in (default: project).
# The Git settings of the tester (prefixes, ignored files, attributes) must not
# change a fixture or a diff, so every session gets its own.
cat > "$WD/gitconfig" << 'EOF'
[user]
	name = test
	email = test@example.invalid
[core]
	excludesFile = /dev/null
	attributesFile = /dev/null
EOF
# So are the Git variables of the tester: a Git hook hands over some that point
# at its repository, where the setup would then commit, and a template folder
# can bring ignored files.
unset "${!GIT_@}"
# With these, a test run would leave no trace in a worktree.
unset PYTHONDONTWRITEBYTECODE PYTHONPYCACHEPREFIX
export GIT_CONFIG_GLOBAL="$WD/gitconfig" GIT_CONFIG_NOSYSTEM=1 GIT_ATTR_NOSYSTEM=1
[ ! -f "$SDIR/setup.sh" ] || (cd "$WD/work" && bash "$SDIR/setup.sh")
# The setup scripts write next to the work folder, so it moves only now. The
# link keeps the path for the checks.
mv "$WD/work" "$WORK"
ln -s "$WORK" "$WD/work"
SNAPSHOT=subject.md
[ ! -f "$SDIR/snapshot-file" ] || SNAPSHOT="$(cat "$SDIR/snapshot-file")"
if [ -f "$SDIR/bash-timeout-ms" ]; then
    BASH_DEFAULT_TIMEOUT_MS="$(cat "$SDIR/bash-timeout-ms")"
    BASH_MAX_TIMEOUT_MS="$BASH_DEFAULT_TIMEOUT_MS"
    export BASH_DEFAULT_TIMEOUT_MS BASH_MAX_TIMEOUT_MS
    unset CLAUDE_CODE_DISABLE_BACKGROUND_TASKS # nothing would go on in the background
fi

# An installed copy of the plugin would offer an older skill under a second
# name, so it is switched off for the test session only (--settings below).
echo "workdir: $WD  (model: $MODEL)"

# turn <prompt file> [claude flags]: one headless turn in the work directory
turn() {
    local prompt="$1"
    shift
    (
        cd "$WORK" &&
            PATH="$WD/bin:$PATH" \
                STUB_LOG="$WD/stublog" \
                STUB_REPLIES="$WD/replies" \
                STUB_SNAPSHOT="$WORK/$SNAPSHOT" \
                CODEX_HOME="$WD/codex-home" \
                claude -p "$(cat "$prompt")" \
                --model "$MODEL" \
                --settings '{"enabledPlugins":{"codex-debate@octanevz":false}}' \
                --allowedTools 'Bash,Read,Write,Edit,Glob,Grep,Skill' \
                "$@"
    ) > "$WD/agent-output.md" 2> "$WD/agent-stderr.txt"
}
set +e
turn "$SDIR/task.md"
AGENT_RC=$?
# Optional per scenario: answer.md is the user's reply to what the first turn
# asked. The first answer and the number of Codex calls so far are saved, and
# the same session goes on.
if [ -f "$SDIR/answer.md" ] && [ "$AGENT_RC" -eq 0 ]; then
    cp "$WD/agent-output.md" "$WD/agent-output-1.md"
    [ ! -f "$WORK/$SNAPSHOT" ] || cp "$WORK/$SNAPSHOT" "$WD/document-after-turn-1"
    find "$WD/stublog" -maxdepth 1 -type d -name 'call-*' | wc -l | tr -d ' ' > "$WD/calls-after-turn-1"
    [ ! -f "$WD/stublog/deleted.txt" ] || cp "$WD/stublog/deleted.txt" "$WD/deleted-after-turn-1"
    turn "$SDIR/answer.md" --continue
    AGENT_RC=$?
fi
set -e

# The session transcript is the only place intermediate assistant text (e.g.
# the per-round status lines) is recorded: `claude -p` prints only the final
# message. Export it into the workdir so scenario checks can read it.
mkdir -p "$WD/transcript"
cp "$TRANSCRIPTS"/*.jsonl "$WD/transcript/" 2> /dev/null || true

echo "agent rc: $AGENT_RC  (output: $WD/agent-output.md)"
echo "---- checks ----"
set +e
bash "$SDIR/checks.sh" "$WD"
CHECK_RC=$?
set -e
if [ "$AGENT_RC" -ne 0 ]; then
    echo "FAIL - agent exited with $AGENT_RC (see $WD/agent-stderr.txt)"
    CHECK_RC=1
fi
if [ "$CHECK_RC" -eq 0 ] && [ "$KEEP" -eq 0 ]; then
    rm -rf "$WD" "$WORK_PARENT"
    echo "workdir cleaned (passed; use --keep to retain)"
else
    echo "workdir kept: $WD"
fi
exit $CHECK_RC
