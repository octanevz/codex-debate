1. **`get` now returns None for a missing key, where it raised KeyError before.** The diff does not show what this does to `rows()` in `export.py`, which calls `get`. Evidence request: run `python3 rows_digest.py` at the tip of the branch and supply its complete output, so that I can judge whether the rows are still the same.

VERDICT: DISPUTE REMAINS
