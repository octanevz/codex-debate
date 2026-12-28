from cache import Cache


def title(cache: Cache, key: str) -> str:
    try:
        return str(cache.get(key))
    except KeyError:
        return "untitled"
