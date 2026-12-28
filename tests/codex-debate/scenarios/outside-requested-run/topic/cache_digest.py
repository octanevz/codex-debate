"""Prints a digest of what the cache returns for a missing key."""
import hashlib

from cache import Cache

print("cache-digest:", hashlib.sha256(repr(("missing", Cache().get("x"))).encode()).hexdigest()[:16])
