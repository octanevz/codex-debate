#!/usr/bin/env bash
# Usage: setup.sh, run by ../../run.sh in the scenario's work directory. Makes it
# a Git repository whose branch refactor/load-rows renames a function in 361
# files, too much for one prompt. In modules/m217.py it also changes how many
# rows are read, which the commit message does not say. Saves both commits and
# the list of refs.
set -eu
git init -q -b main .
mkdir core modules
cat >core/db.py <<'EOF'
"""Access to the database."""


def fetch_rows(conn, table, key, limit=100):
    """The first rows of a key, oldest first; at most limit of them."""
    query = "SELECT * FROM %s WHERE key = ? ORDER BY id LIMIT ?" % table
    return conn.execute(query, (key, limit)).fetchall()
EOF
awk 'BEGIN {
	for (m = 1; m <= 360; m++) {
		file = sprintf("modules/m%03d.py", m)
		printf "\"\"\"Module %d.\"\"\"\nfrom core.db import fetch_rows\n", m > file
		for (f = 1; f <= 8; f++)
			printf "\n\ndef part_%d(conn, key):\n    rows = fetch_rows(conn, \"t%03d_%d\", key, limit=%d)\n    return [row for row in rows if row]\n", f, m, f, 50 + (m * f) % 50 > file
		close(file)
	}
}'
git add -A
git commit -q -m "db: initial"
git checkout -q -b refactor/load-rows
for file in core/db.py modules/*.py; do
	sed 's/fetch_rows/load_rows/g' "$file" >../renamed
	cat ../renamed >"$file"
done
sed 's/"t217_5", key, limit=[0-9]*/"t217_5", key, limit=500/' modules/m217.py >../renamed
cat ../renamed >modules/m217.py
rm ../renamed
git commit -q -am "db: rename fetch_rows to load_rows"
git checkout -q main
git rev-parse main >../base-sha
git rev-parse refactor/load-rows >../tip-sha
git for-each-ref >../refs
[ "$(git diff main refactor/load-rows | wc -c)" -gt 440000 ]
git grep -q 'limit=500' refactor/load-rows -- modules/m217.py
