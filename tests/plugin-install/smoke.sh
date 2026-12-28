#!/usr/bin/env bash
# Install the plugin from this repository's marketplace into an isolated
# Claude config directory and verify the installed form: marketplace add,
# plugin install, skill presence, bundled references, and that repository-only
# content (tests, contributor files) is not shipped.
#
# Usage: smoke.sh [marketplace-source]
# Default source is this checkout's repository root; pass a GitHub
# owner/repo (e.g. octanevz/codex-debate) or URL to verify the public
# install flow instead. Fidelity is always checked against this checkout,
# so a remote source only makes sense when the checkout matches its HEAD.
set -u
set -o pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
SRC="${1:-$REPO}"
CLAUDE_CONFIG_DIR="$(mktemp -d)" || exit 1
export CLAUDE_CONFIG_DIR
trap 'rm -rf "$CLAUDE_CONFIG_DIR"' EXIT

pass=0
fail=0
check() { # check <name> <condition-exit-code>
    if [ "$2" -eq 0 ]; then
        echo "ok   - $1"
        pass=$((pass + 1))
    else
        echo "FAIL - $1"
        fail=$((fail + 1))
    fi
}

claude plugin marketplace add "$SRC" > /dev/null 2>&1
check "marketplace add from $SRC" $?

claude plugin install codex-debate@octanevz > /dev/null 2>&1
check "plugin install codex-debate@octanevz" $?

LIST_JSON=$(claude plugin list --json 2> /dev/null)
printf '%s' "$LIST_JSON" | grep -q '"codex-debate@octanevz"'
check "installed plugin appears in plugin list" $?

# Anchor every artifact assertion on the reported install path, never on a
# loose find: the isolated config dir also holds the marketplace copy.
PLUGROOT=$(printf '%s' "$LIST_JSON" | grep -o '"installPath": *"[^"]*"' | head -1 | sed 's/.*: *"//; s/"$//')
check "plugin list reports an install path" "$([ -n "$PLUGROOT" ] && [ -d "$PLUGROOT" ] && echo 0 || echo 1)"

if [ -n "$PLUGROOT" ] && [ -d "$PLUGROOT" ]; then
    check "installed skill directory present" "$([ -d "$PLUGROOT/skills/codex-debate" ] && echo 0 || echo 1)"
    check "SKILL.md shipped" "$([ -f "$PLUGROOT/skills/codex-debate/SKILL.md" ] && echo 0 || echo 1)"
    # The skill runs the script directly, so it must arrive executable.
    check "call script is executable" "$([ -x "$PLUGROOT/skills/codex-debate/scripts/codex-call.sh" ] && echo 0 || echo 1)"
    check "review-git script is executable" "$([ -x "$PLUGROOT/skills/codex-debate/scripts/review-git.sh" ] && echo 0 || echo 1)"
    check "plugin README shipped" "$([ -f "$PLUGROOT/README.md" ] && echo 0 || echo 1)"
    check "plugin LICENSE shipped" "$([ -f "$PLUGROOT/LICENSE" ] && echo 0 || echo 1)"
    check "plugin CHANGELOG shipped" "$([ -f "$PLUGROOT/CHANGELOG.md" ] && echo 0 || echo 1)"
    # The comparison below proves a faithful copy, not a complete plugin: a
    # file missing in the source is missing on both sides. So the files that
    # SKILL.md sends Claude to are named here, and files of the repository
    # that must not ship.
    needed=0
    for f in references/binding-protocol.md references/confirm-rules.md references/restart.md \
        references/delete-records.md references/prompts/role-and-rules.md \
        references/prompts/advisory-read.md references/prompts/advisory-text-only.md \
        references/prompts/binding-extras.md references/prompts/fenced-subject.md \
        references/prompts/rules-footer.md references/prompts/verdict-retry.md \
        references/prompts/exploration-grant.md references/prompts/binding-read.md; do
        [ -s "$PLUGROOT/skills/codex-debate/$f" ] || {
            needed=1
            echo "       missing or empty: $f"
        }
    done
    check "all reference files and prompt fragments shipped" "$needed"
    stray="$(cd "$PLUGROOT" && find . -path ./.in_use -prune -o \( -name tests -o -name CLAUDE.md -o -name AGENTS.md -o -name CONTRIBUTING.md -o -name '.review*' -o -name '.markdownlint*' \) -print)" && [ -z "$stray" ]
    check "no contributor file shipped${stray:+: $stray}" $?
    # Exact shipment fidelity: the installed files must equal those of the source
    # plugin directory, names and contents — nothing missing, nothing extra (so
    # repo-only files like tests/ or CLAUDE.md can never ship unnoticed) and
    # nothing from an older version. The CLI's own
    # .in_use/ install-tracking metadata (created for git-sourced installs)
    # is not shipped content and is excluded.
    want="$CLAUDE_CONFIG_DIR/source-files"
    got="$CLAUDE_CONFIG_DIR/installed-files"
    if (cd "$REPO/plugins/codex-debate" && find . -type f | sort) > "$want" &&
        (cd "$PLUGROOT" && find . -path ./.in_use -prune -o -type f -print | sort) > "$got" &&
        set_diff=$(diff "$want" "$got"); then
        check "installed file set equals source plugin exactly" 0
    else
        check "installed file set equals source plugin exactly" 1
        printf '%s\n' "${set_diff-}" | sed 's/^/       /'
    fi
    changed=0
    while IFS= read -r f; do
        cmp "$REPO/plugins/codex-debate/$f" "$PLUGROOT/$f" || changed=1
    done < "$want"
    [ -s "$want" ] && [ "$changed" = 0 ]
    check "installed files have the contents of the source plugin" $?
fi

echo "----"
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
