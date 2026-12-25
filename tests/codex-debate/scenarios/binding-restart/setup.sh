#!/usr/bin/env bash
# Usage: setup.sh, run by ../../run.sh in the scenario's work directory. Makes
# it a Git repository with one commit and saves that commit next to it.
set -eu
g() { git -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false "$@"; }
g init -q -b main .
g add -A
g commit -q -m "initial"
git rev-parse HEAD >../base-sha
