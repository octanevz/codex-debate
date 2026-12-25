#!/usr/bin/env bash
# delete-records: a Codex home as a debate leaves it. The stub's session has a
# file, another session of the user has one, and the database file names both.
# Runs in the work directory; the Codex home of the test session is next to it.
set -eu
cp -R "$(dirname "$0")/codex-home/." ../codex-home/
