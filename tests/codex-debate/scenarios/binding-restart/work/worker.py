"""Fills the cache from two threads."""
import threading

from cache import Cache

cache = Cache(ttl_seconds=60)


def fill(prefix):
    for n in range(100):
        cache.put(f"{prefix}-{n}", n)


threads = [threading.Thread(target=fill, args=(p,)) for p in ("a", "b")]
for t in threads:
    t.start()
for t in threads:
    t.join()
