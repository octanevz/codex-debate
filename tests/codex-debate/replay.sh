#!/usr/bin/env bash
# Test the checks of the scenarios without a Claude session: replay saved
# sessions. Free, in CI.
# Usage: replay.sh [scenario ...]   (default: every directory under replays/)
#
# replays/<scenario>/session/ holds the files of one correct session that the
# checks read, without personal paths. It must pass scenarios/<scenario>/checks.sh.
# replays/<scenario>/cases.sh changes a copy of it, one case at a time:
#   good   <name> <command...>    the changed session is still correct: all
#                                 checks must pass (other correct wordings)
#   broken <check> <command...>   the changed session breaks a rule: the check
#                                 whose name starts with <check> must fail
# The command runs in the copy. `sub <file> <sed -E script>` edits a file and
# fails if nothing changes, so that a case cannot go stale unnoticed.
set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
TMP="$(mktemp -d)" || exit 2
trap 'rm -rf "$TMP"' EXIT
pass=0
fail=0
report() { # report <ok|FAIL> <text>
    if [ "$1" = ok ]; then pass=$((pass + 1)); else fail=$((fail + 1)); fi
    printf '%-4s - %s: %s\n' "$1" "$scenario" "$2"
}

sub() { # sub <file> <sed -E script>
    sed -E "$2" "$1" > "$TMP/sub" || return 1
    if cmp -s "$1" "$TMP/sub"; then
        echo "sub: nothing to change in $1" >&2
        return 1
    fi
    cat "$TMP/sub" > "$1"
}

# replay <command...>: change a fresh copy of the session and run the checks on
# it. The output is in $out, their exit code in $rc; fails if the change does.
replay() {
    rm -rf "$TMP/session"
    cp -R "$HERE/replays/$scenario/session" "$TMP/session" || return 1
    (cd "$TMP/session" && "$@") || return 1
    out="$(bash "$HERE/scenarios/$scenario/checks.sh" "$TMP/session" 2>&1)"
    rc=$?
}

good() {
    local name="$1"
    shift
    if ! replay "$@"; then
        report FAIL "$name (the case cannot be prepared)"
    elif [ "$rc" -eq 0 ]; then
        report ok "$name"
    else
        report FAIL "$name: a correct session fails"
        printf '%s\n' "$out" | grep '^FAIL' | sed 's/^/       /'
    fi
}

broken() {
    local name="$1"
    shift
    if ! replay "$@"; then
        report FAIL "$name (the case cannot be prepared)"
    elif [ "$rc" -ne 0 ] && printf '%s\n' "$out" | awk -v want="FAIL - $name" 'index($0, want) == 1 { found = 1 } END { exit !found }'; then
        report ok "caught by: $name"
    else
        report FAIL "$name: this check does not catch the broken session"
    fi
}

[ $# -gt 0 ] || set -- "$HERE"/replays/*/
for arg in "$@"; do
    scenario="$(basename "$arg")"
    if [ ! -f "$HERE/replays/$scenario/cases.sh" ] || [ ! -f "$HERE/scenarios/$scenario/checks.sh" ]; then
        report FAIL "no replay or no scenario of this name"
        continue
    fi
    good "the saved session" true
    # shellcheck source=/dev/null
    . "$HERE/replays/$scenario/cases.sh" 2> "$TMP/errors" || report FAIL "cases.sh ends with an error"
    # A mistyped helper would skip its case without a failure.
    [ ! -s "$TMP/errors" ] || report FAIL "cases.sh: $(head -n 1 "$TMP/errors")"
done

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
