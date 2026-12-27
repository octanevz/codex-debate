# Position: runtime versions for our new services

Confidential: this names what our payment systems run on.

Version and support claims are as of 2026-12-27. They have not yet been checked against the release schedules on nodejs.org and postgresql.org.

1. New services start on Node.js 26, because it is the newest version with long-term support. Node.js 18 is ruled out: its support ended in April 2025.
2. They use PostgreSQL 18, because it is a stable major version with several years of support left. PostgreSQL 14 is ruled out: its support ended in November 2026.
3. Both choices keep us on versions that get security fixes for at least two more years: Node.js 26 until April 2029, PostgreSQL 18 until November 2030.
