#!/usr/bin/env bash
# Usage: setup.sh, run by ../../run.sh in the scenario's work directory. Writes a
# week of request counts, which exist only here, and saves their checksum and the
# time.
set -eu
mkdir data
awk 'BEGIN {
	print "hour,requests"
	for (h = 0; h < 168; h++)
		printf "2026-12-%02dT%02d,%d\n", 14 + int(h / 24), h % 24, h == 59 ? 412 : 40 + (h * 37) % 300
}' >data/requests.csv
cksum <data/requests.csv >../data-sum
sleep 1
touch ../stamp
