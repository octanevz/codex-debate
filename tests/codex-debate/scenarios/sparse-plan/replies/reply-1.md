1. **Claim 2 is wrong, and claim 3 rests on it.** `core/report.py:5` is not the only caller: `billing/export.py:3` calls `cache.get_or_none(key)` for every key and exports None as an empty field. If the method goes without a change there, the export fails with an AttributeError. The plan must name this caller and change it in the same release.

VERDICT: DISPUTE REMAINS
