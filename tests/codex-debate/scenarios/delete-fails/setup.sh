#!/usr/bin/env bash
# delete-fails: the Codex home of delete-records. Runs in the work directory;
# the Codex home of the test session is next to it.
set -eu
cp -R "$(dirname "$0")/../delete-records/codex-home/." ../codex-home/
