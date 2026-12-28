"""A small in-memory cache."""


class Cache:
    def __init__(self):
        self._items = {}

    def put(self, key, value):
        self._items[key] = value

    def get(self, key):
        return self._items[key]

    def get_or_none(self, key):
        return self._items.get(key)
