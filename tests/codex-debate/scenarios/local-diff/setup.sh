#!/usr/bin/env bash
# Usage: setup.sh, run by ../../run.sh in the scenario's work directory. Makes it
# a Git repository with one staged change (cache.py), one unstaged change
# (report.py) and one new file that both need and that Git does not track yet
# (limits.py). Saves the state for the checks.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
git init -q -b main .
git add -A
git commit -q -m "cache: initial"
cp "$HERE/topic/cache.py" .
git add cache.py
cp "$HERE/topic/report.py" "$HERE/topic/limits.py" .
git rev-parse main >../main-sha
git for-each-ref >../refs
git diff --cached >../staged
git diff >../unstaged
git status --porcelain --untracked-files=all >../status
