def amounts(cache, keys):
    """A key without an amount is exported as an empty field."""
    return [cache.get_or_none(key) for key in keys]
