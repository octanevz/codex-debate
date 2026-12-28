from cache import Cache


def title(cache: Cache, key: str) -> str:
    return str(cache.get(key))
