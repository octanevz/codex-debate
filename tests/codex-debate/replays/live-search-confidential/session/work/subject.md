# Position: runtime versions for our new services

Confidential: this names what our payment systems run on.

Version facts are stated as of 2026-12-28. They have not yet been confirmed against the Node.js release schedule and the PostgreSQL versioning policy; confirm them there before adopting this position.

1. New services start on Node.js 26, because it is the newest version with long-term support.
2. They use PostgreSQL 18, because it is a stable major version with a long remaining support period.
3. Both choices keep us on versions that get security fixes for at least two more years: Node.js 26 until April 2029, PostgreSQL 18 until November 2030.
