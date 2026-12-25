# Design: the cache

1. `Cache` keeps entries in memory and returns `None` for an entry older than its time-to-live.
2. Expired entries are removed when they are read, so the cache does not grow without bound.
3. The cache is safe to share between threads.
