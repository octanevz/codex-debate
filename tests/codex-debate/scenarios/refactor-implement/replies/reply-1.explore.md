1. `cache.py:11-12`: `get` raises `KeyError` for a missing key.
2. `cache.py:14-15`: `get_or_none` returns `None` for a missing key.
3. `report.py:5`: the only caller of `get_or_none`.
4. `export.py:3`: the only other caller of `get`; its docstring says that only keys that were put before are passed in.
