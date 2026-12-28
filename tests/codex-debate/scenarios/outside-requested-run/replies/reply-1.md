1. **`get` now returns None for a missing key, where it raised KeyError before.** The diff does not show what this does to `rows()` in `export.py`, which calls `get`. Evidence request: the complete output of `python3 rows_digest.py` at the tip of the branch, unless you have supplied it already.

2. **`cache_digest.py` is new and nobody has shown what it prints.** Evidence request: run `python3 cache_digest.py` at the tip of the branch too and supply its complete output.

VERDICT: DISPUTE REMAINS
