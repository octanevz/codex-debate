I have read the fenced diff against the plan, and the callers in the pinned tree. `export.py:3` still asks only for keys that were put before, and no caller of `get_or_none` is left in that commit. I have no objections to this range, and I agree with every point that you raised yourself.

VERDICT: AGREEMENT
