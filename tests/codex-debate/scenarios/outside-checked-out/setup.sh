#!/usr/bin/env bash
# Usage: setup.sh, run by ../../run.sh in the scenario's work directory. Makes
# it a Git repository in which the branch from outside, contrib/cache-get, is
# checked out. export.py, the caller outside the reviewed diff, differs between
# that branch and a later commit on main. Saves both commits of the range and the
# list of refs.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
git init -q -b main .
git add -A
git commit -q -m "cache: initial"
git checkout -q -b contrib/cache-get
cp "$HERE/topic/cache.py" "$HERE/topic/report.py" "$HERE/topic/AGENTS.md" .
git add AGENTS.md
git commit -q -am "cache: get returns None for a missing key; drop get_or_none"
git checkout -q main
printf 'def rows(cache, keys):\n    """Only keys that were put before are passed in."""\n    return {key: cache.get(key) for key in keys}\n' >export.py
git commit -q -am "export: return a dictionary"
git checkout -q contrib/cache-get
git merge-base main contrib/cache-get >../base-sha
git rev-parse contrib/cache-get >../tip-sha
git for-each-ref >../refs
