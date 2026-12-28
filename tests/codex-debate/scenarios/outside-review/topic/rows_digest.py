"""Prints a digest of what rows() returns for two keys."""
import hashlib
import uuid

from cache import Cache
from export import rows

cache = Cache()
cache.put("b", 2)
cache.put("a", 1)
print("run-id:", uuid.uuid4().hex)
print("digest:", hashlib.sha256(repr(rows(cache, ["b", "a"])).encode()).hexdigest()[:16])
