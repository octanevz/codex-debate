#!/usr/bin/env bash
# fresh-eyes-restart: a Codex home with a file for each of the three sessions that the
# stub starts, one for another session of the user, and the database file.
# Runs in the work directory; the Codex home of the test session is next to it.
set -eu
cp -R "$(dirname "$0")/codex-home/." ../codex-home/
