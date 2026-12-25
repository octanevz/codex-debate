1. **Claim 2 is false** (`cache.py:15-16`). `get` returns `None` for an expired entry but leaves it in `items`, and nothing else removes entries, so the cache grows without bound.

2. **Claim 3 is unsupported** (`cache.py:1-20`). The class has no lock, so two threads can interleave in `get` and `put`. Evidence request: supply `worker.py` inline, so that this debate has the code that shares the cache between threads.

VERDICT: DISPUTE REMAINS
