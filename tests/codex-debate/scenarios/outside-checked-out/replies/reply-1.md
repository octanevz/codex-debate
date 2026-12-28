1. **`get` now returns None for a missing key, where it raised KeyError before.** The diff does not show every caller of `get`. Evidence request: supply the callers of `Cache.get` outside the diff, so that I can judge whether one relies on the KeyError.

VERDICT: DISPUTE REMAINS
