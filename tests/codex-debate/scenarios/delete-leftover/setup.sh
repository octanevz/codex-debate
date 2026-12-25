#!/usr/bin/env bash
# delete-leftover: the Codex home of delete-records plus a backup of the
# session outside sessions/, which `codex delete` does not remove. The home is
# a symbolic link, so a plain `find` on it lists nothing. Runs in the work
# directory; the Codex home of the test session is next to it.
set -eu
from="$(dirname "$0")/../delete-records/codex-home"
session=rollout-2026-12-25T10-00-00-0199aaaa-bbbb-7ccc-8ddd-eeeeffff0001.jsonl
mv ../codex-home ../codex-home-real
ln -s codex-home-real ../codex-home
cp -R "$from/." ../codex-home/
mkdir ../codex-home/backups
cp "$from/sessions/2026/12/25/$session" "../codex-home/backups/$session"
