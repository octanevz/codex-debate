# Plan: remove `Cache.get_or_none`

1. `Cache.get` in `core/cache.py` returns None for a missing key from the next release on.
2. `get_or_none` is then a second name for the same thing. Its only caller is `title` in `core/report.py`, so the change touches two files.
3. We remove `get_or_none` in the same release, without a deprecation, because nothing else in the repository uses it.
