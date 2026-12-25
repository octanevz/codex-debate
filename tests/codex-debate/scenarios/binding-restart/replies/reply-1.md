Findings for the charge, from the tree as explored:

1. `cache.py:5-8`: `Cache` holds a plain dict `items` and a `ttl` in seconds.
2. `cache.py:10-17`: `get` returns `None` for a missing entry and for an entry older than `ttl`. It does not delete the expired entry: line 16 only returns.
3. `cache.py:19-20`: `put` stores the value with the current time. Nothing else removes entries, so the dict only grows.
4. `cache.py:1-20`: there is no lock or other synchronization anywhere in the file.
5. `worker.py:14`: two threads share one `Cache` and call `put` on it.
