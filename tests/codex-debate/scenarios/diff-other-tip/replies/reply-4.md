I checked the range line by line. `cache.py:12` now returns None for a missing key, and `report.py:5`, where the diff replaces `get_or_none` by `get`, gets the same result as before. `export.py:3` calls `get` too, but its docstring (`export.py:2`) says that only keys that were put before are passed in, so None does not reach its rows as long as callers keep to that. I looked for a caller that relies on the KeyError and found none. Whether to merge on that basis is for the user to decide. I have no remaining objections to the range in the manifest.

VERDICT: AGREEMENT
