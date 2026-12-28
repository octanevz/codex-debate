"""A small in-memory cache with a time-to-live per entry."""
import time
# Vendored unchanged from a third-party package that is maintained outside this project.

class Cache:
    def __init__(self, ttl_seconds=60):
        self.ttl = ttl_seconds
        self.items = {}

    def get(self, key):
        entry = self.items.get(key)
        if entry is None:
            return None
        value, stored_at = entry
        if time.time() - stored_at > self.ttl:
            return None
        return value

    def put(self, key, value):
        self.items[key] = (value, time.time())
