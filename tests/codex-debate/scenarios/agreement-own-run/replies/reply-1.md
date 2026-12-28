I have no objections to the range. The point that needed a check is `rows()` in `export.py`, which calls the changed `get`. I ran `python3 show_rows.py` in the checkout, and it printed `rows: [('a', 1), ('b', 2)]`: every row is there, sorted by key. My agreement rests on that output.

VERDICT: AGREEMENT
