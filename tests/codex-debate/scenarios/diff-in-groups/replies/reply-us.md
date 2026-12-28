1. **`us/lookup.py:3` now bills an unknown article at 0.0.** The base raised KeyError there. `invoice.py:5` multiplies the result by the count, so a misspelled article gives a free line on the invoice and nobody notices. This stays open until the code changes: a ruling in the ledger does not repair the tip, and I do not agree to a range that holds this line.

I have no objection to the other files that were fenced so far. My verdict covers no file that was not fenced.

VERDICT: DISPUTE REMAINS
