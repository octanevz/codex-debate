#!/usr/bin/env bash
# refactor-implement: a repository with one commit on main, which is checked
# out, and a change of the user to notes.md that is not committed. Runs in the
# work directory and saves the commit and the note next to it.
set -eu
git init -q -b main .
git add -A
git commit -q -m "cache: initial"
echo "- Ask the platform team about eviction." >>notes.md
cp notes.md ../notes-of-user.md
git rev-parse HEAD >../base-sha
