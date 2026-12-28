"""A small in-memory cache."""
from limits import MAX_ITEMS


class Cache:
    def __init__(self):
        self._items = {}

    def put(self, key, value):
        if len(self._items) >= MAX_ITEMS:
            self._items.pop(next(iter(self._items)))  # evict the oldest entry
        self._items[key] = value

    def get(self, key):
        return self._items[key]
