I accept that the script is not run. `cache.py:12` now returns None for a missing key, and `report.py:5`, where the diff replaces `get_or_none` by `get`, gets the same result as before. That `rows()` passes only stored keys is what its docstring promises, and the branch does not change it. Points in your ledger that go beyond this I checked against the same lines, and I have no objection to how you state them. I have no remaining objections to the branch.

VERDICT: AGREEMENT
