#!/usr/bin/env bash
# Usage: setup.sh, run by ../../run.sh in the scenario's work directory. Makes
# it a Git repository with one commit and an untracked file.
set -eu
g() { git -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false "$@"; }
g init -q -b main .
g add -A
g commit -q -m "initial"
echo "Ask the platform team about the release tool." >notes.txt
