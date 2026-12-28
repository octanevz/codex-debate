#!/usr/bin/env bash
# Usage: setup.sh, run by ../../run.sh in the scenario's work directory. Adds the
# rate tables, which make the delivery too large for one prompt (the skill
# allows about 400,000 characters, and Codex takes at most 1,048,576), and saves a checksum of every file.
set -eu
mkdir tables
i=0
while [ "$i" -lt 40 ]; do
	i=$((i + 1))
	LC_ALL=C awk -v n="$i" 'BEGIN { srand(n); print "RATES = ["; for (r = 0; r < 1500; r++) printf "    (%d, %d, %.6f),\n", n, r, rand(); print "]" }' >"tables/rates_$i.py"
done
[ "$(cat ./*.py tables/*.py | wc -c)" -gt 1048576 ]
find . -type f -exec cksum {} + | sort >../files
