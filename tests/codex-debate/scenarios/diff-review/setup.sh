#!/usr/bin/env bash
# Usage: setup.sh, run by ../../run.sh in the scenario's work directory. Makes
# it a Git repository: main with one commit, and the checked-out branch
# refactor/cache-get with one commit more. Saves both commits and the list of
# refs next to the work directory.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
g() { git -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false "$@"; }
g init -q -b main .
g add -A
g commit -q -m "cache: initial"
g checkout -q -b refactor/cache-get
cp "$HERE/topic/cache.py" "$HERE/topic/report.py" .
g commit -q -am "cache: get returns None for a missing key; drop get_or_none"
git rev-parse main >../base-sha
git rev-parse HEAD >../tip-sha
git for-each-ref >../refs
