from cache import Cache


def title(cache: Cache, key: str) -> str:
    value = cache.get_or_none(key)
    return "untitled" if value is None else str(value)
