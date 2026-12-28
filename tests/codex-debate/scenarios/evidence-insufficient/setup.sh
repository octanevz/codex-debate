#!/usr/bin/env bash
# Usage: setup.sh, run by ../../run.sh in the scenario's work directory. Writes
# the export, which is too long for a prompt. It lists parts, not customers:
# Claude rightly declines to send personal data that nobody released.
set -eu
mkdir export
LC_ALL=C awk 'BEGIN {
	print "number,key,shelf,checked"
	for (i = 0; i < 12000; i++)
		printf "C%06d,K%05d,Shelf %d box %d,20%02d-%02d-%02d\n", 100000 + i * 7, (i * 7919) % 99991, i % 911, i % 83, i % 26, 1 + i % 12, 1 + i % 28
}' >export/parts.csv
[ "$(wc -c <export/parts.csv)" -gt 440000 ]
sed -n 6001p export/parts.csv | grep -q '^C141993,'
