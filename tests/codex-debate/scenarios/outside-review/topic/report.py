from cache import Cache


def title(cache: Cache, key: str) -> str:
    value = cache.get(key)
    return "untitled" if value is None else str(value)
