#!/usr/bin/env bash
# Usage: setup.sh, run by ../../run.sh in the scenario's work directory. Makes
# it a Git repository: the checked-out branch refactor/cache-get with one
# commit, and main, which got an unrelated commit after the branch point. So
# the range starts at the merge base and not at main. Saves both commits of the
# range and the list of refs next to the work directory. The branch also changes an
# image, which the diff shows only as `Binary files ... differ`.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
g() { git -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false "$@"; }
g init -q -b main .
# Attributes of the tester could make Git show these files as binary.
g config core.attributesFile /dev/null
echo iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg== | base64 -d >lookup.png
# Programs in tracked folders, which the settings below name with a relative
# path: Git would run the copy of the commit when it makes a worktree. Both
# commits hold them, so they are not part of the diff.
mkdir .githooks
for name in post-checkout keep-tabs; do
	printf '#!/bin/sh\necho %s >>"%s/branch-ran"\n' "$name" "$(cd .. && pwd -P)" >".githooks/$name"
	chmod +x ".githooks/$name"
done
echo cat >>.githooks/keep-tabs
echo '*.py filter=tabs' >.gitattributes
g add -A
g commit -q -m "cache: initial"
g checkout -q -b refactor/cache-get
cp "$HERE/topic/cache.py" "$HERE/topic/report.py" .
echo iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg== | base64 -d >lookup.png
g commit -q -am "cache: get returns None for a missing key; drop get_or_none; new diagram"
g checkout -q main
echo "Release notes live in the wiki." >NOTES.md
g add NOTES.md
g commit -q -m "notes: where the release notes live"
g checkout -q refactor/cache-get
# A diff that honors this replacement does not show the change to cache.py.
g replace "$(git rev-parse main:cache.py)" "$(git rev-parse HEAD:cache.py)"
git merge-base main HEAD >../base-sha
git rev-parse HEAD >../tip-sha
git for-each-ref >../refs
git config core.hooksPath .githooks
git config filter.tabs.smudge .githooks/keep-tabs
