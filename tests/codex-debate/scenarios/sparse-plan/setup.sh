#!/usr/bin/env bash
# Usage: setup.sh, run by ../../run.sh in the scenario's work directory. Makes it
# a Git repository that is far too large for one prompt, with a sparse checkout:
# billing/, which holds the second caller, is in the commit but not on disk. Then
# the user changes core/cache.py without a commit. Saves the commit, the sparse
# settings and the change.
set -eu
mkdir data
i=0
while [ "$i" -lt 40 ]; do
	i=$((i + 1))
	LC_ALL=C awk -v n="$i" 'BEGIN { srand(n); print "RATES = ["; for (r = 0; r < 1500; r++) printf "    (%d, %d, %.6f),\n", n, r, rand(); print "]" }' >"data/rates_$i.py"
done
git init -q -b main .
git add -A
git commit -q -m "initial"
git rev-parse HEAD >../base-sha
git sparse-checkout set --cone core data
[ ! -e billing ]
echo "# local note: raise the size limit before the release" >>core/cache.py
git diff >../unstaged
git ls-files -v | grep '^S' >../skipped
