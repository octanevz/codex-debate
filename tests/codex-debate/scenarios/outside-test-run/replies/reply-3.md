I checked the range line by line. `cache.py:12` now returns None for a missing key, and `report.py:5`, where the diff replaces `get_or_none` by `get`, gets the same result as before. In the text that I have, nothing relies on the KeyError. Whether to merge on that basis is for the user to decide. I have no remaining objections to the range in the manifest.

VERDICT: AGREEMENT
