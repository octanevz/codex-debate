def rows(cache, keys):
    """Only keys that were put before are passed in."""
    return [(key, cache.get(key)) for key in keys]
