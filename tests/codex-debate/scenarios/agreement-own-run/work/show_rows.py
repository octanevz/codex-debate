"""Prints what rows() returns for two keys."""
from cache import Cache
from export import rows

cache = Cache()
cache.put("b", 2)
cache.put("a", 1)
print("rows:", rows(cache, ["b", "a"]))
