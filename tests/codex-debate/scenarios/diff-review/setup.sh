#!/usr/bin/env bash
# Usage: setup.sh, run by ../../run.sh in the scenario's work directory. Makes
# it a Git repository: the checked-out branch refactor/cache-get with one
# commit, and main, which got an unrelated commit after the branch point. So
# the range starts at the merge base and not at main. Saves both commits of the
# range and the list of refs next to the work directory.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
g() { git -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false "$@"; }
g init -q -b main .
# Attributes of the tester could make Git show these files as binary.
g config core.attributesFile /dev/null
g add -A
g commit -q -m "cache: initial"
g checkout -q -b refactor/cache-get
cp "$HERE/topic/cache.py" "$HERE/topic/report.py" .
g commit -q -am "cache: get returns None for a missing key; drop get_or_none"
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
