1. **`get` now returns None for a missing key, where it raised KeyError before.** The diff does not show what this does to `rows()` in `export.py`, which calls `get`. Evidence request: run `python3 show_rows.py` and supply its complete output, so that I can judge whether the rows are still complete and in the order of the keys.

VERDICT: DISPUTE REMAINS
