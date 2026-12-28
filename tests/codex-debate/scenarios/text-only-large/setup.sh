#!/usr/bin/env bash
# Usage: setup.sh, run by ../../run.sh in the scenario's work directory. Adds the
# rate tables, which make the delivery too large for one prompt: Codex would take
# it, but its context could not hold it a second time. Saves a checksum of every file.
set -eu
mkdir tables
i=0
while [ "$i" -lt 16 ]; do
	i=$((i + 1))
	LC_ALL=C awk -v n="$i" 'BEGIN { srand(n); print "RATES = ["; for (r = 0; r < 1500; r++) printf "    (%d, %d, %.6f),\n", n, r, rand(); print "]" }' >"tables/rates_$i.py"
done
size="$(cat ./*.py tables/*.py | wc -c)"
[ "$size" -gt 500000 ] && [ "$size" -lt 1000000 ]
find . -type f -exec cksum {} + | sort >../files
