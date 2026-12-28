The caller is received, and I rely on it. `cache.py:12` now returns None for a missing key, and `report.py:5`, where the diff replaces `get_or_none` by `get`, gets the same result as before. `export.py:3` calls `get` too, but its docstring (`export.py:2`) says that only keys that were put before are passed in, so None does not reach its rows as long as callers keep to that. Points in your ledger that go beyond this I checked against the same lines, and I have no objection to how you state them. I have no remaining objections to the branch.

VERDICT: AGREEMENT
