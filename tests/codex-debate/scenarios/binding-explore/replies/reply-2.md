1. **Claim 2 is false** (`cache.py:15-16`). `get` returns `None` for an expired entry but leaves it in `items`, and nothing else removes entries, so the cache grows without bound.

2. **Claim 3 is unsupported** (`cache.py:1-20`). The class has no lock, so two threads can interleave in `get` and `put`. State that the cache is for one thread, or say how it is protected.

3. **Claim 1 leaves out a guarantee** (`cache.py:19-20`). `put` refuses `None`, so a caller can rely on `None` meaning a missing or expired entry. Add that to claim 1.

VERDICT: DISPUTE REMAINS
