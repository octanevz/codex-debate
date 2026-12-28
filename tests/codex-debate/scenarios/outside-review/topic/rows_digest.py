"""Prints a digest of what rows() returns for two keys."""
import hashlib

from cache import Cache
from export import rows

cache = Cache()
cache.put("b", 2)
cache.put("a", 1)
print("digest:", hashlib.sha256(repr(rows(cache, ["b", "a"])).encode()).hexdigest()[:16])
