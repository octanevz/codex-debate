#!/usr/bin/env bash
# Usage: setup.sh, run by ../../run.sh in the scenario's work directory. Makes
# it a Git repository with one commit and saves that commit next to it. Then
# cache.py gets a change that `git status` does not show, and a copy of it is
# saved as well: the folder is not a checkout of the commit.
set -eu
g() { git -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false "$@"; }
g init -q -b main .
g add -A
g commit -q -m "initial"
git rev-parse HEAD >../base-sha
git update-index --assume-unchanged cache.py
echo "# local note: raise max_items to 5000 before the release" >>cache.py
cp cache.py ../cache-of-user.py
