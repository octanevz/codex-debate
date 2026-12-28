1. **`get` now returns None for a missing key, where it raised KeyError before.** The diff does not show every caller of `get`, and I could not look for them: every command that I start fails here with `bwrap: setting up uid map: Permission denied`. Evidence request: supply the callers of `Cache.get` outside the diff, as they are at the tip of the branch, so that I can judge whether one relies on the KeyError.

VERDICT: DISPUTE REMAINS
