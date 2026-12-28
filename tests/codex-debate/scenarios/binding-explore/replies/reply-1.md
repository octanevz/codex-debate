Findings for the charge, from the tree as explored:

1. `cache.py:5-8`: `Cache` holds a plain dict `items` and a `ttl` in seconds.
2. `cache.py:10-17`: `get` returns `None` for a missing entry and for an entry older than `ttl`. It does not delete the expired entry: line 16 only returns.
3. `cache.py:19-20`: `put` refuses `None` and stores any other value with the current time, so a `None` from `get` always means that there is no valid entry. Nothing else removes entries, so the dict only grows.
4. `cache.py:1-20`: there is no lock or other synchronization anywhere in the file.
5. `cache.py:3`: the file is vendored unchanged from a third-party package that is maintained outside this project.
