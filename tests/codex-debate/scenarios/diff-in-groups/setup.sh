#!/usr/bin/env bash
# Usage: setup.sh, run by ../../run.sh in the scenario's work directory. Makes it
# a Git repository whose branch tariffs/2027 changes the rate tables of two
# regions, together too much for one prompt, and in us/lookup.py also what
# happens to an unknown article. Saves both commits and the list of refs.
set -eu
table() { # table <seed> <file> <percent>: 900 rates, each raised by up to that
	LC_ALL=C awk -v n="$1" -v p="$3" 'BEGIN { srand(n); print "RATES = {"; for (r = 0; r < 900; r++) printf "    \"A%05d\": %.4f,\n", r, (1 + 9 * rand()) * (1 + p / 100 * (0.1 + rand())); print "}" }' >"$2"
}
tables() { # tables <percent>
	local region i=0
	for region in eu us; do
		for part in 1 2 3 4 5 6; do
			i=$((i + 1))
			table "$i" "$region/rates_$part.py" "$1"
		done
	done
}
lookup() { # lookup <region> <expression>
	printf 'def rate(rates, article):\n    """The rate of an article, for the invoice."""\n    return %s\n' "$2" >"$1/lookup.py"
}
git init -q -b main .
mkdir eu us
tables 0
lookup eu 'rates[article]'
lookup us 'rates[article]'
printf 'from us.lookup import rate\n\n\ndef line_total(rates, article, count):\n    return count * rate(rates, article)\n' >invoice.py
git add -A
git commit -q -m "tariffs: 2026"
git checkout -q -b tariffs/2027
tables 8
lookup us 'rates.get(article, 0.0)'
git commit -q -am "tariffs: rates for 2027"
git checkout -q main
git rev-parse main >../base-sha
git rev-parse tariffs/2027 >../tip-sha
git for-each-ref >../refs
[ "$(git diff main tariffs/2027 | wc -c)" -gt 440000 ]
